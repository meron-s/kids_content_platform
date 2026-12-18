import bcrypt from 'bcryptjs';
import { prisma } from '../src/config/database';
import { logger } from '../src/utils/logger';

async function main() {
  logger.info('Seeding initial development data...');

  const passwordHash = await bcrypt.hash('1234', 12);
  const pinHash = await bcrypt.hash('1234', 10);
  const creatorHash = await bcrypt.hash('1234', 12);

  // 1. Super Admin User
  const admin = await prisma.user.upsert({
    where: { email: 'admin@ethio-kids.com' },
    update: {
      phone: '+251911000000',
      passwordHash,
      status: 'ACTIVE',
    },
    create: {
      email: 'admin@ethio-kids.com',
      phone: '+251911000000',
      passwordHash,
      role: 'SUPER_ADMIN',
      status: 'ACTIVE',
      emailVerifiedAt: new Date(),
      phoneVerifiedAt: new Date(),
    },
  });
  logger.info(`Seeded Super Admin user: ${admin.email}`);

  // 2. Demo Parent User with 2 Children
  const parentUser = await prisma.user.upsert({
    where: { email: 'parent@ethio-kids.com' },
    update: {
      phone: '+251911223344',
      passwordHash,
      status: 'ACTIVE',
    },
    create: {
      email: 'parent@ethio-kids.com',
      phone: '+251911223344',
      passwordHash,
      role: 'PARENT',
      status: 'ACTIVE',
      emailVerifiedAt: new Date(),
      phoneVerifiedAt: new Date(),
      parentProfile: {
        create: {
          fullName: 'Abebe Bikila',
          parentPinHash: pinHash,
          preferredLang: 'am',
          children: {
            create: [
              {
                nickname: 'Liya',
                ageBand: 'PRESCHOOL',
                languagePref: 'am',
                dailyLimitMin: 60,
                bedtimeStart: '20:00',
                bedtimeEnd: '06:00',
              },
              {
                nickname: 'Nahom',
                ageBand: 'SCHOOL_AGE',
                languagePref: 'am',
                dailyLimitMin: 90,
              },
            ],
          },
        },
      },
    },
  });
  logger.info(`Seeded Demo Parent: ${parentUser.email} with 2 child profiles`);

  // 3. Demo Content Creator User
  const creatorUser = await prisma.user.upsert({
    where: { email: 'creator@ethio-kids.com' },
    update: {
      phone: '+251922334455',
      passwordHash: creatorHash,
      status: 'ACTIVE',
    },
    create: {
      email: 'creator@ethio-kids.com',
      phone: '+251922334455',
      passwordHash: creatorHash,
      role: 'CREATOR',
      status: 'ACTIVE',
      emailVerifiedAt: new Date(),
      phoneVerifiedAt: new Date(),
      creatorProfile: {
        create: {
          displayName: 'Ethio Tales Animation Studio',
          bio: 'Creating traditional Ethiopian folk animated stories for children.',
          country: 'ET',
          status: 'APPROVED',
          paymentPref: 'TELEBIRR',
        },
      },
    },
  });
  logger.info(`Seeded Demo Creator: ${creatorUser.email} (Status: APPROVED)`);

  // 4. Initial Video Categories (created for Admin CMS)
  const initialCategories = [
    {
      name: 'ተረቶች (Tales)',
      slug: 'tales',
      description: 'የኢትዮጵያ ባህላዊና አስተማሪ ተረቶች',
      ageEligibility: 'PRESCHOOL' as const,
      displayOrder: 1,
    },
    {
      name: 'ትርዒቶች (Shows)',
      slug: 'shows',
      description: 'አዝናኝ የህፃናት ትርዒቶችና ፕሮግራሞች',
      ageEligibility: 'SCHOOL_AGE' as const,
      displayOrder: 2,
    },
    {
      name: 'አኒሜሽን (Animation)',
      slug: 'animation',
      description: 'የሀገር በቀል አኒሜሽን ፊልሞችና ካርቱኖች',
      ageEligibility: 'PRESCHOOL' as const,
      displayOrder: 3,
    },
    {
      name: 'ትምህርት (Education)',
      slug: 'education',
      description: 'ፊደል፣ ቁጥር፣ ሳይንስና አጠቃላይ እውቀት',
      ageEligibility: 'TODDLER' as const,
      displayOrder: 4,
    },
    {
      name: 'ሙዚቃ (Music)',
      slug: 'music',
      description: 'የህፃናት መዝሙሮችና ባህላዊ ዜማዎች',
      ageEligibility: 'TODDLER' as const,
      displayOrder: 5,
    },
  ];

  for (const cat of initialCategories) {
    await prisma.category.upsert({
      where: { slug: cat.slug },
      update: {
        name: cat.name,
        description: cat.description,
        ageEligibility: cat.ageEligibility,
        displayOrder: cat.displayOrder,
      },
      create: {
        name: cat.name,
        slug: cat.slug,
        description: cat.description,
        ageEligibility: cat.ageEligibility,
        displayOrder: cat.displayOrder,
        isActive: true,
      },
    });
  }
  logger.info(`Seeded ${initialCategories.length} video categories for Admin.`);
}

main()
  .catch((e) => {
    logger.error('Seeding failed:', e);
    process.exit(1);
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
