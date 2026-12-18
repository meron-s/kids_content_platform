import fs from "fs";
import path from "path";
import { NotFoundError } from "../../errors/app-error";

export interface AvatarItem {
  id: string;
  englishName: string;
  amharicName: string;
  englishTitle: string;
  amharicTitle: string;
  category: "HERO" | "CARTOON" | "ANIMAL" | "CULTURE";
  avatarUrl: string;
  badgeColor: string;
  displayOrder: number;
  isActive: boolean;
  createdAt: string;
  updatedAt: string;
}

const AVATARS_FILE_PATH = path.join(__dirname, "../../data/avatars.json");

function readAvatarsFromFile(): AvatarItem[] {
  try {
    if (!fs.existsSync(AVATARS_FILE_PATH)) {
      return [];
    }
    const data = fs.readFileSync(AVATARS_FILE_PATH, "utf-8");
    return JSON.parse(data) as AvatarItem[];
  } catch (error) {
    console.error("Failed to read avatars file:", error);
    return [];
  }
}

function writeAvatarsToFile(avatars: AvatarItem[]): void {
  const dir = path.dirname(AVATARS_FILE_PATH);
  if (!fs.existsSync(dir)) {
    fs.mkdirSync(dir, { recursive: true });
  }
  fs.writeFileSync(AVATARS_FILE_PATH, JSON.stringify(avatars, null, 2), "utf-8");
}

export async function getAllAvatars(): Promise<AvatarItem[]> {
  const avatars = readAvatarsFromFile();
  return avatars.sort((a, b) => a.displayOrder - b.displayOrder);
}

export async function getActiveAvatars(): Promise<AvatarItem[]> {
  const avatars = readAvatarsFromFile();
  return avatars
    .filter((a) => a.isActive)
    .sort((a, b) => a.displayOrder - b.displayOrder);
}

export async function getAvatarById(id: string): Promise<AvatarItem> {
  const avatars = readAvatarsFromFile();
  const avatar = avatars.find((a) => a.id === id);
  if (!avatar) {
    throw new NotFoundError(`Avatar with id "${id}" not found`);
  }
  return avatar;
}

export async function createAvatar(data: {
  id?: string;
  englishName: string;
  amharicName: string;
  englishTitle?: string;
  amharicTitle?: string;
  category?: "HERO" | "CARTOON" | "ANIMAL" | "CULTURE";
  avatarUrl: string;
  badgeColor?: string;
  displayOrder?: number;
  isActive?: boolean;
}): Promise<AvatarItem> {
  const avatars = readAvatarsFromFile();
  const baseId =
    data.id?.trim().toLowerCase().replace(/[^a-z0-9_-]+/g, "-") ||
    data.englishName.trim().toLowerCase().replace(/[^a-z0-9_-]+/g, "-") ||
    `avatar-${Date.now()}`;

  let finalId = baseId;
  let counter = 1;
  while (avatars.some((a) => a.id === finalId)) {
    finalId = `${baseId}-${counter++}`;
  }

  const now = new Date().toISOString();
  const newAvatar: AvatarItem = {
    id: finalId,
    englishName: data.englishName.trim(),
    amharicName: data.amharicName.trim(),
    englishTitle: data.englishTitle?.trim() || "",
    amharicTitle: data.amharicTitle?.trim() || "",
    category: data.category || "HERO",
    avatarUrl: data.avatarUrl.trim(),
    badgeColor: data.badgeColor || "#2E7D32",
    displayOrder: data.displayOrder ?? avatars.length + 1,
    isActive: data.isActive ?? true,
    createdAt: now,
    updatedAt: now,
  };

  avatars.push(newAvatar);
  writeAvatarsToFile(avatars);
  return newAvatar;
}

export async function updateAvatar(
  id: string,
  data: Partial<Omit<AvatarItem, "id" | "createdAt" | "updatedAt">>,
): Promise<AvatarItem> {
  const avatars = readAvatarsFromFile();
  const index = avatars.findIndex((a) => a.id === id);
  if (index === -1) {
    throw new NotFoundError(`Avatar with id "${id}" not found`);
  }

  const current = avatars[index];
  const updated: AvatarItem = {
    ...current,
    ...data,
    updatedAt: new Date().toISOString(),
  };

  avatars[index] = updated;
  writeAvatarsToFile(avatars);
  return updated;
}

export async function deleteAvatar(id: string): Promise<{ success: boolean; id: string }> {
  const avatars = readAvatarsFromFile();
  const index = avatars.findIndex((a) => a.id === id);
  if (index === -1) {
    throw new NotFoundError(`Avatar with id "${id}" not found`);
  }

  avatars.splice(index, 1);
  writeAvatarsToFile(avatars);
  return { success: true, id };
}
