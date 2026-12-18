import { Request, Response, NextFunction } from "express";
import * as ledgerService from "./ledger.service";
import { formatSuccessResponse } from "../../utils/response";
import { prisma } from "../../config/database";
import { NotFoundError } from "../../errors/app-error";

export async function getBalanceHandler(
  req: Request,
  res: Response,
  next: NextFunction
): Promise<void> {
  try {
    const creator = await prisma.creatorProfile.findUnique({
      where: { userId: req.user!.id },
    });
    if (!creator) throw new NotFoundError("Creator profile not found");

    const summary = await ledgerService.getCreatorBalance(creator.id);
    res.status(200).json(formatSuccessResponse(summary));
  } catch (error) {
    next(error);
  }
}

export async function getLedgerHistoryHandler(
  req: Request,
  res: Response,
  next: NextFunction
): Promise<void> {
  try {
    const creator = await prisma.creatorProfile.findUnique({
      where: { userId: req.user!.id },
    });
    if (!creator) throw new NotFoundError("Creator profile not found");

    const page = req.query.page ? parseInt(req.query.page as string, 10) : 1;
    const limit = req.query.limit ? parseInt(req.query.limit as string, 10) : 20;

    const history = await ledgerService.getLedgerHistory(creator.id, page, limit);
    res.status(200).json(formatSuccessResponse(history));
  } catch (error) {
    next(error);
  }
}
