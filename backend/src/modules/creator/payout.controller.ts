import { Request, Response, NextFunction } from "express";
import * as payoutService from "./payout.service";
import * as monetizationService from "./monetization.service";
import { formatSuccessResponse } from "../../utils/response";

export async function requestPayoutHandler(
  req: Request,
  res: Response,
  next: NextFunction
): Promise<void> {
  try {
    const { amount, paymentMethod, paymentAccount, accountName, notes } = req.body;
    const parsedAmount =
      amount !== undefined && amount !== null && `${amount}`.trim() !== ""
        ? Number(amount)
        : 0;
    const result = await payoutService.requestPayout(req.user!.id, {
      amount: Number.isNaN(parsedAmount) ? 0 : parsedAmount,
      paymentMethod,
      paymentAccount,
      accountName,
      notes,
    });
    res.status(201).json(formatSuccessResponse(result, result.message));
  } catch (error) {
    next(error);
  }
}

export async function listCreatorPayoutsHandler(
  req: Request,
  res: Response,
  next: NextFunction
): Promise<void> {
  try {
    const payouts = await payoutService.listCreatorPayouts(req.user!.id);
    res.status(200).json(formatSuccessResponse(payouts));
  } catch (error) {
    next(error);
  }
}

export async function listAllPayoutsHandler(
  req: Request,
  res: Response,
  next: NextFunction
): Promise<void> {
  try {
    const status = req.query.status as string | undefined;
    const page = req.query.page ? parseInt(req.query.page as string, 10) : 1;
    const limit = req.query.limit ? parseInt(req.query.limit as string, 10) : 20;

    const list = await payoutService.listAllPayouts({ status, page, limit });
    res.status(200).json(formatSuccessResponse(list));
  } catch (error) {
    next(error);
  }
}

export async function approvePayoutHandler(
  req: Request,
  res: Response,
  next: NextFunction
): Promise<void> {
  try {
    const withdrawalId = req.params.id as string;
    const { amount, notes } = req.body || {};
    const parsedAmount =
      amount !== undefined && amount !== null && `${amount}`.trim() !== ""
        ? Number(amount)
        : undefined;
    const result = await payoutService.approvePayout(req.user!.id, withdrawalId, {
      amount: parsedAmount,
      notes,
    });
    res.status(200).json(formatSuccessResponse(result, "Payout approved successfully"));
  } catch (error) {
    next(error);
  }
}

export async function disbursePayoutHandler(
  req: Request,
  res: Response,
  next: NextFunction
): Promise<void> {
  try {
    const withdrawalId = req.params.id as string;
    const { transactionRef, amount, notes } = req.body || {};
    const parsedAmount =
      amount !== undefined && amount !== null && `${amount}`.trim() !== ""
        ? Number(amount)
        : undefined;
    const result = await payoutService.disbursePayout(
      req.user!.id,
      withdrawalId,
      transactionRef,
      { amount: parsedAmount, notes }
    );
    res.status(200).json(formatSuccessResponse(result, "Payout disbursed successfully"));
  } catch (error) {
    next(error);
  }
}

export async function rejectPayoutHandler(
  req: Request,
  res: Response,
  next: NextFunction
): Promise<void> {
  try {
    const withdrawalId = req.params.id as string;
    const { reason } = req.body;
    const result = await payoutService.rejectPayout(
      req.user!.id,
      withdrawalId,
      reason || "Payout request rejected by administration"
    );
    res.status(200).json(formatSuccessResponse(result, "Payout rejected and balance refunded"));
  } catch (error) {
    next(error);
  }
}

export async function getMonetizationSettingsHandler(
  req: Request,
  res: Response,
  next: NextFunction
): Promise<void> {
  try {
    const settings = await monetizationService.getMonetizationSettings();
    res.status(200).json(formatSuccessResponse(settings));
  } catch (error) {
    next(error);
  }
}

export async function updateMonetizationSettingsHandler(
  req: Request,
  res: Response,
  next: NextFunction
): Promise<void> {
  try {
    const settings = await monetizationService.updateMonetizationSettings(
      req.user!.id,
      req.body
    );
    res
      .status(200)
      .json(formatSuccessResponse(settings, "Monetization settings updated successfully"));
  } catch (error) {
    next(error);
  }
}

export async function listCreatorsMonetizationHandler(
  req: Request,
  res: Response,
  next: NextFunction
): Promise<void> {
  try {
    const report = await monetizationService.listCreatorsMonetizationReport();
    res.status(200).json(formatSuccessResponse(report));
  } catch (error) {
    next(error);
  }
}

export async function adminCreditEarningsHandler(
  req: Request,
  res: Response,
  next: NextFunction
): Promise<void> {
  try {
    const result = await monetizationService.adminCreditCreatorEarnings(req.user!.id, req.body);
    res
      .status(201)
      .json(formatSuccessResponse(result, "Creator video earnings credited to balance successfully"));
  } catch (error) {
    next(error);
  }
}

export async function adminPayCreatorHandler(
  req: Request,
  res: Response,
  next: NextFunction
): Promise<void> {
  try {
    const result = await monetizationService.adminPayCreator(req.user!.id, req.body);
    res
      .status(201)
      .json(formatSuccessResponse(result, "Creator payout processed and recorded successfully"));
  } catch (error) {
    next(error);
  }
}
