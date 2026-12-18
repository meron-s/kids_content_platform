import { prisma } from "../../config/database";
import * as storageService from "../../services/storage.service";
import {
  BadRequestError,
  NotFoundError,
  ForbiddenError,
} from "../../errors/app-error";
import { CreatorDocumentType, DocumentStatus, CreatorStatus } from "@prisma/client";
import { notifyAdmins } from "../notification/notification.service";

export interface UploadDocumentInput {
  documentType: CreatorDocumentType;
  mediaData: string; // Base64 string or direct URL
  contentType?: string;
}

export async function getVerificationStatus(userId: string) {
  const creator = await prisma.creatorProfile.findUnique({
    where: { userId },
    include: {
      documents: {
        orderBy: { createdAt: "desc" },
      },
    },
  });

  if (!creator) {
    throw new NotFoundError("Creator profile not found");
  }

  const documents = creator.documents.map((doc) => ({
    id: doc.id,
    documentType: doc.documentType,
    fileUrl: doc.fileUrl,
    status: doc.status,
    rejectionReason: doc.rejectionReason,
    reviewedAt: doc.reviewedAt,
    createdAt: doc.createdAt,
  }));

  const hasGovId = documents.some(
    (d) =>
      (d.documentType === CreatorDocumentType.NATIONAL_ID ||
        d.documentType === CreatorDocumentType.PASSPORT) &&
      (d.status === DocumentStatus.VERIFIED || d.status === DocumentStatus.PENDING)
  );

  const hasTaxDoc = documents.some(
    (d) =>
      (d.documentType === CreatorDocumentType.TIN_CERTIFICATE ||
        d.documentType === CreatorDocumentType.BUSINESS_LICENSE) &&
      (d.status === DocumentStatus.VERIFIED || d.status === DocumentStatus.PENDING)
  );

  const hasVerifiedGovId = documents.some(
    (d) =>
      (d.documentType === CreatorDocumentType.NATIONAL_ID ||
        d.documentType === CreatorDocumentType.PASSPORT) &&
      d.status === DocumentStatus.VERIFIED
  );

  const hasVerifiedTaxDoc = documents.some(
    (d) =>
      (d.documentType === CreatorDocumentType.TIN_CERTIFICATE ||
        d.documentType === CreatorDocumentType.BUSINESS_LICENSE) &&
      d.status === DocumentStatus.VERIFIED
  );

  const hasPendingGovId =
    !hasVerifiedGovId &&
    documents.some(
      (d) =>
        (d.documentType === CreatorDocumentType.NATIONAL_ID ||
          d.documentType === CreatorDocumentType.PASSPORT) &&
        d.status === DocumentStatus.PENDING
    );

  const hasPendingTaxDoc =
    !hasVerifiedTaxDoc &&
    documents.some(
      (d) =>
        (d.documentType === CreatorDocumentType.TIN_CERTIFICATE ||
          d.documentType === CreatorDocumentType.BUSINESS_LICENSE) &&
        d.status === DocumentStatus.PENDING
    );

  // National ID & manual approval skipped: verified by default unless rejected/suspended
  const isVerified =
    creator.status !== CreatorStatus.REJECTED &&
    creator.status !== CreatorStatus.SUSPENDED;

  return {
    creatorId: creator.id,
    displayName: creator.displayName,
    status: isVerified ? CreatorStatus.APPROVED : creator.status,
    isVerified,
    hasGovId,
    hasTaxDoc,
    hasVerifiedGovId,
    hasVerifiedTaxDoc,
    hasPendingGovId,
    hasPendingTaxDoc,
    canSubmit: false,
    documents,
  };
}

export async function saveCreatorKycDocument(
  creatorId: string,
  data: UploadDocumentInput
) {
  if (!Object.values(CreatorDocumentType).includes(data.documentType)) {
    throw new BadRequestError(`Invalid document type: ${data.documentType}`);
  }

  let finalUrl: string;

  if (
    data.mediaData.startsWith("http://") ||
    data.mediaData.startsWith("https://")
  ) {
    finalUrl = data.mediaData;
  } else {
    let base64Content = data.mediaData;
    let extension = "jpg";
    let mimeType = data.contentType || "image/jpeg";

    const matches = data.mediaData.match(
      /^data:([a-zA-Z0-9/+-]+);base64,(.+)$/
    );
    if (matches) {
      mimeType = matches[1].toLowerCase();
      base64Content = matches[2];
      if (mimeType.includes("pdf")) {
        extension = "pdf";
      } else if (mimeType.includes("png")) {
        extension = "png";
      } else {
        extension = "jpg";
      }
    }

    const buffer = Buffer.from(base64Content, "base64");
    if (buffer.length === 0) {
      throw new BadRequestError("Invalid document file data provided");
    }

    const storageKey = `kyc/creator_${creatorId}_${data.documentType.toLowerCase()}_${Date.now()}.${extension}`;
    finalUrl = await storageService.uploadBuffer(storageKey, buffer, mimeType);
  }

  return prisma.creatorDocument.create({
    data: {
      creatorId,
      documentType: data.documentType,
      fileUrl: finalUrl,
      status: DocumentStatus.PENDING,
    },
  });
}

export async function uploadDocument(
  userId: string,
  data: UploadDocumentInput
) {
  const creator = await prisma.creatorProfile.findUnique({
    where: { userId },
  });

  if (!creator) {
    throw new NotFoundError("Creator profile not found");
  }

  const document = await saveCreatorKycDocument(creator.id, data);

  if (creator.status === CreatorStatus.REJECTED) {
    await prisma.creatorProfile.update({
      where: { id: creator.id },
      data: { status: CreatorStatus.PENDING_REVIEW },
    });
  }

  await notifyAdmins({
    title: "Creator KYC Document Uploaded",
    message: `${creator.displayName} uploaded a ${data.documentType.replace(/_/g, " ")} document for review.`,
    type: "CREATOR_KYC",
    entityType: "CreatorProfile",
    entityId: creator.id,
  });

  return {
    document,
    message: "Document uploaded successfully and queued for verification",
  };
}

export async function deleteDocument(userId: string, documentId: string) {
  const creator = await prisma.creatorProfile.findUnique({
    where: { userId },
  });

  if (!creator) {
    throw new NotFoundError("Creator profile not found");
  }

  const document = await prisma.creatorDocument.findUnique({
    where: { id: documentId },
  });

  if (!document) {
    throw new NotFoundError("Document not found");
  }

  if (document.creatorId !== creator.id) {
    throw new ForbiddenError("You do not own this document");
  }

  if (document.status === DocumentStatus.VERIFIED) {
    throw new BadRequestError("Cannot delete an already verified document");
  }

  await prisma.creatorDocument.delete({
    where: { id: documentId },
  });

  return { message: "Document deleted successfully" };
}

export async function submitVerification(userId: string) {
  const creator = await prisma.creatorProfile.findUnique({
    where: { userId },
    include: { documents: true },
  });

  if (!creator) {
    throw new NotFoundError("Creator profile not found");
  }

  if (creator.documents.length === 0) {
    throw new BadRequestError(
      "Please upload at least one identification document before submitting for review"
    );
  }

  const updated = await prisma.creatorProfile.update({
    where: { id: creator.id },
    data: {
      status: CreatorStatus.PENDING_REVIEW,
    },
  });

  await notifyAdmins({
    title: "Creator Verification Submitted",
    message: `${creator.displayName} submitted ${creator.documents.length} KYC document(s) for verification.`,
    type: "CREATOR_KYC",
    entityType: "CreatorProfile",
    entityId: creator.id,
  });

  return {
    status: updated.status,
    message: "Creator verification package submitted successfully for administrative review",
  };
}
