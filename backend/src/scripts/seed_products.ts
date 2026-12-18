import { PrismaClient, ContentProductType } from "@prisma/client";

const prisma = new PrismaClient();

async function seedContentProducts() {
  console.log("Seeding Content Products for Ethio Kids Shop...");

  // Find an approved creator or any creator to associate with products
  const creator = await prisma.creatorProfile.findFirst({
    where: { status: "APPROVED" },
  });

  // Find some sample published videos
  const videos = await prisma.video.findMany({
    take: 6,
    select: { id: true, title: true, thumbnailUrl: true },
  });

  const videoIds = videos.map((v) => v.id);

  const products = [
    {
      title: "ፊደል እንማር — Learn Amharic Letters Complete Series",
      slug: "learn-amharic-letters-complete-series",
      description:
        "የአማርኛ ፊደላትን በዘፈን እና በአኒሜሽን የሚያስተምር ተወዳጅ የትምህርት ፓኬጅ። 33ቱንም የሆሄያት ቤተሰቦች ያካተተ የተሟላ ስብስብ።",
      productType: ContentProductType.LEARNING_PACKAGE,
      priceEtb: 149.0,
      priceUsd: 2.99,
      thumbnailUrl:
        videos[0]?.thumbnailUrl ||
        "https://images.unsplash.com/photo-1503676260728-1c00da094a0b?w=800",
      itemIds: videoIds.slice(0, 2),
      creatorId: creator?.id || null,
      isActive: true,
    },
    {
      title: "የቀበሮው ብልሃትና ተረቶች — Classic Ethiopian Folktales Collection",
      slug: "classic-ethiopian-folktales-collection",
      description:
        "በኢትዮጵያ ባህል ውስጥ የሚታወቁ ድንቅ የአያ ጅቦ፣ የቀበሮ እና የእንስሳት ተረቶች በከፍተኛ ጥራት እና በሚያምር ድምፅ የቀረቡበት ተከታታይ ስብስብ።",
      productType: ContentProductType.STORY_COLLECTION,
      priceEtb: 199.0,
      priceUsd: 3.99,
      thumbnailUrl:
        videos[1]?.thumbnailUrl ||
        "https://images.unsplash.com/photo-1512820790803-83ca734da794?w=800",
      itemIds: videoIds.slice(2, 4),
      creatorId: creator?.id || null,
      isActive: true,
    },
    {
      title: "የሂሳብ ጀግኖች — Math Heroes for Preschoolers",
      slug: "math-heroes-for-preschoolers",
      description:
        "ከ 1 እስከ 100 ቁጥሮችን፣ መደመርን እና መቀነስን በጨዋታ መልክ የሚያስተምሩ አስደሳች አኒሜሽኖች።",
      productType: ContentProductType.LEARNING_PACKAGE,
      priceEtb: 129.0,
      priceUsd: 2.49,
      thumbnailUrl:
        videos[2]?.thumbnailUrl ||
        "https://images.unsplash.com/photo-1596495578065-6e0763fa1178?w=800",
      itemIds: videoIds.slice(4, 6),
      creatorId: creator?.id || null,
      isActive: true,
    },
    {
      title: "የልጆች መዝሙሮች እና ካርቱኖች — All-in-One Mega Bundle",
      slug: "kids-megapack-bundle",
      description:
        "ሁሉንም ተወዳጅ የህፃናት መዝሙሮች፣ ትምህርታዊ ቪዲዮዎች እና አዝናኝ ታሪኮች የያዘ የሱፐር ሜጋ ባንድል።",
      productType: ContentProductType.CONTENT_BUNDLE,
      priceEtb: 299.0,
      priceUsd: 5.99,
      thumbnailUrl:
        videos[0]?.thumbnailUrl ||
        "https://images.unsplash.com/photo-1516627145497-ae6968895b74?w=800",
      itemIds: videoIds,
      creatorId: creator?.id || null,
      isActive: true,
    },
  ];

  for (const prod of products) {
    const existing = await prisma.contentProduct.findUnique({
      where: { slug: prod.slug },
    });
    if (!existing) {
      await prisma.contentProduct.create({
        data: {
          title: prod.title,
          slug: prod.slug,
          description: prod.description,
          productType: prod.productType,
          priceEtb: prod.priceEtb,
          priceUsd: prod.priceUsd,
          thumbnailUrl: prod.thumbnailUrl,
          itemIds: prod.itemIds,
          creatorId: prod.creatorId,
          isActive: prod.isActive,
        },
      });
      console.log(`✔ Created product: ${prod.title}`);
    } else {
      console.log(`ℹ Product already exists: ${prod.title}`);
    }
  }

  console.log("Content Products seeded successfully!");
}

seedContentProducts()
  .catch((e) => {
    console.error("Seeding failed:", e);
    process.exit(1);
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
