export interface RegisterParentInput {
  fullName: string;
  phone?: string;
  email?: string;
  password: string;
  parentPin?: string;
  preferredLang?: string;
  childNickname?: string | null;
  childAvatarUrl?: string | null;
  childAgeBand?: string | null;
  dailyLimitMin?: number | null;
}

export interface RegisterCreatorInput {
  displayName: string;
  email: string;
  phone?: string;
  password: string;
  country?: string;
  bio?: string;
  paymentPref?: string;
  paymentAccount?: string | null;
  paymentPhone?: string | null;
  paymentName?: string | null;
  telebirrAccountName?: string | null;
  cbeAccountName?: string | null;
  kycDocumentType?: string | null;
  kycMediaData?: string | null;
  kycContentType?: string | null;
}

export interface LoginInput {
  identifier: string;
  password: string;
  deviceInfo?: string;
}

export interface AuthTokens {
  accessToken: string;
  refreshToken: string;
  expiresIn: number;
}
