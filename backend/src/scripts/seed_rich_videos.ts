import fs from "fs";
import path from "path";
import { randomUUID } from "crypto";
import { S3Client, PutObjectCommand } from "@aws-sdk/client-s3";
import { prisma } from "../config/database";
import { env } from "../config/env";
import * as storageService from "../services/storage.service";
import { VideoStatus, VideoType, AgeBand, MonetizationType } from "@prisma/client";

const s3Client = new S3Client({
  region: env.AWS_REGION || "auto",
  credentials: {
    accessKeyId: env.AWS_ACCESS_KEY_ID!,
    secretAccessKey: env.AWS_SECRET_ACCESS_KEY!,
  },
  endpoint: env.AWS_S3_ENDPOINT,
  forcePathStyle: true,
});

async function uploadToS3(key: string, filePath: string, contentType: string) {
  const fileStream = fs.createReadStream(filePath);
  const stat = fs.statSync(filePath);
  const command = new PutObjectCommand({
    Bucket: env.AWS_S3_BUCKET,
    Key: key,
    Body: fileStream,
    ContentType: contentType,
    ContentLength: stat.size,
  });
  await s3Client.send(command);
  console.log(`Uploaded ${filePath} (${(stat.size / (1024 * 1024)).toFixed(1)} MB) to S3 at: ${key}`);
}

async function main() {
  console.log("=== SEEDING COMPREHENSIVE RICH VIDEO CATALOG FOR ETHIO KIDS ===");

  await storageService.ensureBucketExists();

  // 1. Find or verify approved creator
  let creator = await prisma.creatorProfile.findFirst({
    where: { status: "APPROVED" },
  });
  if (!creator) {
    const defaultUser = await prisma.user.findFirst({ where: { role: "CREATOR" } });
    if (!defaultUser) throw new Error("No creator found.");
    creator = await prisma.creatorProfile.create({
      data: {
        userId: defaultUser.id,
        displayName: "Ethio Tales Animation Studio",
        bio: "Top Ethiopian Children Content Studio",
        status: "APPROVED",
        country: "ET",
      },
    });
  }
  console.log(`Using Creator: ${creator.displayName} (${creator.id})`);

  // 2. Fetch all categories
  const categories = await prisma.category.findMany();
  const catMap = new Map<string, string>();
  for (const c of categories) {
    catMap.set(c.slug.toLowerCase(), c.id);
  }
  console.log("Available Categories:", Array.from(catMap.entries()));

  // 3. Prepare master files in assets/
  const videoFiles = [
    path.resolve(__dirname, "../../../assets/video_2026-11-18_17-32-36.mp4"),
    path.resolve(__dirname, "../../../assets/video_2026-11-18_17-32-38.mp4"),
    path.resolve(__dirname, "../../../assets/video_2026-11-18_17-32-39.mp4"),
  ];

  const thumbFiles = [
    path.resolve(__dirname, "../../../assets/339b62183c33205cb5ea914067eaadc7.jpg"),
    path.resolve(__dirname, "../../../assets/110448ceaadb2ae4285f9c982880f257.jpg"),
    path.resolve(__dirname, "../../../assets/fbc57de3368f08113060325fd59faadd.jpg"),
    path.resolve(__dirname, "../../../assets/thumb/thumb01.jpg"),
    path.resolve(__dirname, "../../../assets/thumb/thumb3.jpg"),
    path.resolve(__dirname, "../../../assets/thumb/hq720.jpg"),
  ];

  // Verify all files exist
  for (const vf of videoFiles) {
    if (!fs.existsSync(vf)) throw new Error(`Missing video asset: ${vf}`);
  }
  for (const tf of thumbFiles) {
    if (!fs.existsSync(tf)) throw new Error(`Missing thumbnail asset: ${tf}`);
  }

  // 4. Upload master media to S3 once
  const uploadedVideoKeys: string[] = [];
  for (let i = 0; i < videoFiles.length; i++) {
    const key = `master-media/videos/ethio_kids_master_${i + 1}.mp4`;
    await uploadToS3(key, videoFiles[i], "video/mp4");
    uploadedVideoKeys.push(key);
  }

  const uploadedThumbUrls: string[] = [];
  const cdnBase = (env.CDN_BASE_URL || "https://pub-869d259e83de464188abb755e4c8eeef.r2.dev").replace(/\/$/, "");

  for (let i = 0; i < thumbFiles.length; i++) {
    const key = `master-media/thumbnails/ethio_kids_thumb_${i + 1}.jpg`;
    await uploadToS3(key, thumbFiles[i], "image/jpeg");
    uploadedThumbUrls.push(`${cdnBase}/${key}`);
  }

  console.log(`Uploaded ${uploadedVideoKeys.length} videos and ${uploadedThumbUrls.length} thumbnails to R2/S3.`);

  // 5. Clean up existing videos to prevent duplicates and ensure clean metadata
  const existingCount = await prisma.video.count();
  console.log(`Current video count before seed: ${existingCount}`);

  // 6. Comprehensive 35-video catalog across all 5 categories & age bands
  const videoCatalog = [
    // --- CATEGORY: TALES (ተረቶች) ---
    {
      title: "የአይጥና የድመት ተረት | አስቂኝ ባህላዊ ተረት",
      description: "በጥንት ዘመን አይጥና ድመት እንዴት እንደተጣሉ የሚተርክ አስቂኝና አስተማሪ ባህላዊ የኢትዮጵያ ተረት። ልጆች ታማኝነትንና ቃል ማክበርን ይማሩበታል። A humorous Ethiopian classic tale explaining the clever rivalry between Cat and Mouse.",
      categorySlug: "tales",
      videoType: VideoType.LONG_FORM,
      ageBand: AgeBand.PRESCHOOL,
      videoIndex: 0,
      thumbIndex: 0,
      tags: ["ተረት", "አይጥ", "ድመት", "ልጆች", "ተረቶች", "ባህል", "animation"],
      durationSec: 169,
    },
    {
      title: "የቀበሮዋ ብልጠት እና የጅቡ ጅልነት | አስተማሪ ተረት",
      description: "ብልኋ ቀበሮ እና የጅቡ አስቂኝ ገጠመኝ። አስተዋይነት ከጉልበት እንደሚበልጥ ለልጆች የሚያስተምር ተወዳጅ ተረት። The clever fox outsmarting the silly hyena in the Ethiopian highlands.",
      categorySlug: "tales",
      videoType: VideoType.LONG_FORM,
      ageBand: AgeBand.SCHOOL_AGE,
      videoIndex: 1,
      thumbIndex: 1,
      tags: ["ቀበሮ", "ጅብ", "ተረት", "አስተማሪ", "ትምህርት", "ታሪክ"],
      durationSec: 157,
    },
    {
      title: "የጦጣዋ ፍርድ | ጥንታዊ የኢትዮጵያ ተረት ለህፃናት",
      description: "ሁለት እንስሳት በተጣሉ ጊዜ የጦጣዋ ብልህ ዳኝነት። ፍትህና እኩልነትን ለህፃናት በቀላል መንገድ የሚያስተምር። Ancient fable about monkey wisdom, fairness, and justice.",
      categorySlug: "tales",
      videoType: VideoType.LONG_FORM,
      ageBand: AgeBand.PRESCHOOL,
      videoIndex: 2,
      thumbIndex: 2,
      tags: ["ጦጣ", "ፍትህ", "ተረቶች", "ልጆች", "ኢትዮጵያ"],
      durationSec: 174,
    },
    {
      title: "የአህያውና የአንበሳው ጓደኝነት | የልጆች ታሪክ",
      description: "አህያውና የአንበሳው አስደናቂ ጓደኝነት በጫካ ውስጥ። አብሮ መኖርና ፍቅርን የሚያሳይ ጣፋጭ ታሪክ። A heartwarming story of unexpected friendship between the donkey and the gentle lion.",
      categorySlug: "tales",
      videoType: VideoType.LONG_FORM,
      ageBand: AgeBand.TODDLER,
      videoIndex: 0,
      thumbIndex: 3,
      tags: ["አህያ", "አንበሳ", "ጓደኝነት", "ተረት", "ልጆች"],
      durationSec: 169,
    },
    {
      title: "ንቁው እረኛ እና ተኩላው | አስተማሪ የልጆች ተረት",
      description: "እውነተኝነት በህይወት ውስጥ የከበረ ዋጋ እንዳለው የሚያስረዳ ታዋቂ ተረት። ልጆች እውነት መናገርን ይማሩበታል። The boy who learned the profound value of honesty and integrity.",
      categorySlug: "tales",
      videoType: VideoType.LONG_FORM,
      ageBand: AgeBand.SCHOOL_AGE,
      videoIndex: 1,
      thumbIndex: 4,
      tags: ["እረኛ", "ተኩላ", "እውነት", "ተረት", "ስነምግባር"],
      durationSec: 157,
    },
    {
      title: "ጥንቸሏና ኤሊዋ በኢትዮጵያ ተራሮች | የጀግንነት ተረት",
      description: "ትዕግስትና ፅናት ሁልጊዜ ያሸንፋሉ! የኤሊዋ ፅናት ከፈጣኗ ጥንቸል ጋር በሰሜን ተራሮች የተደረገ ሩጫ። The Tortoise and the Hare race reimagined in Ethiopia's Simien Mountains.",
      categorySlug: "tales",
      videoType: VideoType.SHORT_FORM,
      ageBand: AgeBand.TODDLER,
      videoIndex: 2,
      thumbIndex: 5,
      tags: ["ኤሊ", "ጥንቸል", "ሩጫ", "አጭርቪዲዮ", "shorts"],
      durationSec: 45,
    },
    {
      title: "የአያ ጅቦ አስቂኝ ጀብዱ | አጭር የልጆች ተረት",
      description: "አያ ጅቦ በገበያው ቀን ያጋጠመው አስቂኝ ክስተት! ፈጣንና አዝናኝ የህፃናት አጭር ቪዲዮ። Silly short adventure of uncle hyena visiting the vibrant village market.",
      categorySlug: "tales",
      videoType: VideoType.SHORT_FORM,
      ageBand: AgeBand.PRESCHOOL,
      videoIndex: 0,
      thumbIndex: 0,
      tags: ["ጅብ", "ገበያ", "አስቂኝ", "shorts", "ተረት"],
      durationSec: 52,
    },

    // --- CATEGORY: ANIMATION (አኒሜሽን) ---
    {
      title: "የአደይ አበባ ጉዞ | አስደሳች የልጆች አኒሜሽን",
      description: "በአደይ አበባ ሜዳ ውስጥ ከጓደኞቻችን ጋር የምናደርገው አስደሳች ጉዞ! ለልጆች ተፈጥሮን፣ ፍቅርንና ደስታን የሚያስተምር ውብ የኢትዮጵያ አኒሜሽን ፊልም። Joyful Ethiopian children animation exploring nature, colors, and friendship.",
      categorySlug: "animation",
      videoType: VideoType.LONG_FORM,
      ageBand: AgeBand.PRESCHOOL,
      videoIndex: 0,
      thumbIndex: 0,
      tags: ["አደይአበባ", "አኒሜሽን", "የልጆች", "ተፈጥሮ", "እንቁጣጣሽ", "ethiopiankids", "animation"],
      durationSec: 169,
    },
    {
      title: "ትንሹ አንበሳ ጫካ ውስጥ | 3D አኒሜሽን ፊልም",
      description: "ትንሹ የአንበሳ ግልገል በኢትዮጵያ ሰፊ ሸለቆዎች ውስጥ አዳዲስ ነገሮችን ሲመረምር። የሚያምር ቀለምና ድምፅ ያለው የ3D አኒሜሽን። Little Lion Cub exploring the beautiful valleys of Ethiopia in glorious 3D animation.",
      categorySlug: "animation",
      videoType: VideoType.LONG_FORM,
      ageBand: AgeBand.TODDLER,
      videoIndex: 1,
      thumbIndex: 1,
      tags: ["አንበሳ", "አኒሜሽን", "3D", "ካርቱን", "እንስሳት"],
      durationSec: 157,
    },
    {
      title: "የደመናው ጉዞ እና ዝናቡ | አስደናቂ ካርቱን",
      description: "ትንሿ ደመና እንዴት ወደ ዝናብ ተቀይራ አበቦችን እንደምታጠጣ የሚያሳይ ድንቅ የአኒሜሽን ፊልም። A poetic and magical journey of little raincloud nourishing wildflowers.",
      categorySlug: "animation",
      videoType: VideoType.LONG_FORM,
      ageBand: AgeBand.SCHOOL_AGE,
      videoIndex: 2,
      thumbIndex: 2,
      tags: ["ደመና", "ዝናብ", "ካርቱን", "ተፈጥሮ", "ሳይንስ"],
      durationSec: 174,
    },
    {
      title: "የፀሐይ ብርሃን ጓደኞች | አዝናኝ የጠዋት አኒሜሽን",
      description: "ጠዋት ፀሐይ ስትወጣ ወፎች፣ አበቦች እና ህፃናት በደስታ የሚነቁበት የብርሃን ታሪክ። Sunbeam friends bringing joy to the children as a bright new day begins.",
      categorySlug: "animation",
      videoType: VideoType.LONG_FORM,
      ageBand: AgeBand.PRESCHOOL,
      videoIndex: 0,
      thumbIndex: 3,
      tags: ["ፀሐይ", "ጠዋት", "አኒሜሽን", "ደስታ", "ካርቱን"],
      durationSec: 169,
    },
    {
      title: "ቡችላው ቶቶ እና ድመቷ ሚሚ | የጀብዱ አኒሜሽን",
      description: "ሁለቱ ተወዳጅ የቤት እንስሳት በጓሮው ውስጥ የተደበቀውን የወርቅ አጥንት ፍለጋ የሚያደርጉት አዝናኝ ጉዞ። Toto the puppy and Mimi the kitty solving backyard mysteries.",
      categorySlug: "animation",
      videoType: VideoType.LONG_FORM,
      ageBand: AgeBand.TODDLER,
      videoIndex: 1,
      thumbIndex: 4,
      tags: ["ቡችላ", "ድመት", "ጀብዱ", "አኒሜሽን", "ልጆች"],
      durationSec: 157,
    },
    {
      title: "የቀስተ ደመናው ምስጢር | ውብ የህፃናት አኒሜሽን",
      description: "ከዝናብ በኋላ ሰማይ ላይ የሚወጣው 7 ቀለማት ቀስተ ደመና ታሪክ። Colorful rainbow wonders inspiring curiosity and imagination in toddlers.",
      categorySlug: "animation",
      videoType: VideoType.SHORT_FORM,
      ageBand: AgeBand.SCHOOL_AGE,
      videoIndex: 2,
      thumbIndex: 5,
      tags: ["ቀስተደመና", "ቀለማት", "shorts", "አኒሜሽን"],
      durationSec: 48,
    },
    {
      title: "የጠፈር ተጓዡ ህፃን | አጭር ካርቱን",
      description: "በህልሙ ወደ ከዋክብት የተጓዘው ህፃን አጭር አኒሜሽን። Dreams of reaching the shining stars and exploring the moon.",
      categorySlug: "animation",
      videoType: VideoType.SHORT_FORM,
      ageBand: AgeBand.PRE_TEEN,
      videoIndex: 0,
      thumbIndex: 0,
      tags: ["ጠፈር", "ኮከብ", "ሳይንስ", "shorts", "ካርቱን"],
      durationSec: 59,
    },

    // --- CATEGORY: EDUCATION (ትምህርት) ---
    {
      title: "የአማርኛ ፊደላት መማሪያ | ሀ ሁ ሂ ሃ ሄ ህ ሆ",
      description: "ልጆች የአማርኛ ፊደላትን በቀላል ዜማ እና በሚያምሩ ምስሎች በፍጥነት እንዲማሩ የሚያስችል ድንቅ ትምህርታዊ ቪዲዮ። Learn the Ge'ez Amharic alphabet with catchy songs and delightful visuals.",
      categorySlug: "education",
      videoType: VideoType.LONG_FORM,
      ageBand: AgeBand.TODDLER,
      videoIndex: 1,
      thumbIndex: 1,
      tags: ["ፊደል", "አማርኛ", "ትምህርት", "ሀሁሂ", "ትምህርታዊ", "alphabets"],
      durationSec: 157,
    },
    {
      title: "ቁጥሮችን በጨዋታ እንማር | 1 እስከ 20 ቆጠራ",
      description: "አንድ፣ ሁለት፣ ሦስት... እያልን ኳሶችን፣ ፍራፍሬዎችንና ከዋክብትን እንቁጠር! Counting 1 to 20 in Amharic with playful interactive animations.",
      categorySlug: "education",
      videoType: VideoType.LONG_FORM,
      ageBand: AgeBand.TODDLER,
      videoIndex: 2,
      thumbIndex: 2,
      tags: ["ቁጥሮች", "ቆጠራ", "ሂሳብ", "ትምህርት", "123"],
      durationSec: 174,
    },
    {
      title: "የእንስሳት ድምፅና ስማቸው | ለታዳጊዎች ትምህርት",
      description: "ላም፣ በግ፣ ፈረስ፣ አንበሳና ወፍ ምን አይነት ድምፅ ያሰማሉ? ለህፃናት አዝናኝ የእንስሳት ድምፅ ትምህርት። Animal sounds and vocabulary in Amharic for curious young minds.",
      categorySlug: "education",
      videoType: VideoType.LONG_FORM,
      ageBand: AgeBand.TODDLER,
      videoIndex: 0,
      thumbIndex: 3,
      tags: ["እንስሳት", "ድምፅ", "ትምህርት", "የቤትእንስሳት"],
      durationSec: 169,
    },
    {
      title: "ቀለማትን እንወቅ | ቢጫ፣ ቀይ፣ ሰማያዊ፣ አረንጓዴ",
      description: "የቀለማት ዓለም በልጆች ዙሪያ! ልጆች ዋና ዋና ቀለማትን በምሳሌዎች በቀላሉ ይለያሉ። Exploring the rich world of colors through everyday objects in nature.",
      categorySlug: "education",
      videoType: VideoType.LONG_FORM,
      ageBand: AgeBand.PRESCHOOL,
      videoIndex: 1,
      thumbIndex: 4,
      tags: ["ቀለማት", "ቀይ", "ቢጫ", "ሰማያዊ", "አረንጓዴ", "ትምህርት"],
      durationSec: 157,
    },
    {
      title: "የፀሐይ ስርዓት እና ፕላኔቶች | ቀላል ሳይንስ ለልጆች",
      description: "ምድር፣ ጨረቃና ፀሐይ እንዴት ይሽከረከራሉ? ለትምህርት ቤት ተማሪዎች የቀረበ ቀላል የሳይንስ ትምህርት። Introduction to our solar system and celestial wonders for school-age explorers.",
      categorySlug: "education",
      videoType: VideoType.LONG_FORM,
      ageBand: AgeBand.SCHOOL_AGE,
      videoIndex: 2,
      thumbIndex: 5,
      tags: ["ሳይንስ", "ፕላኔት", "ምድር", "ፀሐይ", "ጠፈር"],
      durationSec: 174,
    },
    {
      title: "የሰውነታችን ክፍሎችና ንፅህና | ጤናማ ልጆች",
      description: "እጅን መታጠብ፣ ጥርስን መቦረሽና የሰውነት ክፍሎችን ማወቅ። Fun interactive health, hygiene, and body parts tutorial for kids.",
      categorySlug: "education",
      videoType: VideoType.SHORT_FORM,
      ageBand: AgeBand.PRESCHOOL,
      videoIndex: 0,
      thumbIndex: 0,
      tags: ["ንፅህና", "ጤና", "ጥርስ", "shorts", "ትምህርት"],
      durationSec: 42,
    },
    {
      title: "የሳምንቱ ቀናት በአማርኛ | ፈጣን ትምህርት",
      description: "ሰኞ፣ ማክሰኞ፣ ረቡዕ... የሳምንቱን ቀናት በፍጥነት እንያዝ! Days of the week in Amharic in a rhythmic, easy-to-remember short rhyme.",
      categorySlug: "education",
      videoType: VideoType.SHORT_FORM,
      ageBand: AgeBand.TODDLER,
      videoIndex: 1,
      thumbIndex: 1,
      tags: ["ቀናት", "ሳምንት", "ሰኞ", "ማክሰኞ", "shorts"],
      durationSec: 38,
    },

    // --- CATEGORY: MUSIC (ሙዚቃ) ---
    {
      title: "ኑ አበባ እንትከል! | የህፃናት የተፈጥሮ ፍቅር መዝሙር",
      description: "«ልጆች ልጆች ኑ አበባ እንትከል» - ድምፃዊት ምንታምር ሸጋን፤ ግጥምና ዜማ አሉላ ባህረ። ልጆች ተፈጥሮንና አካባቢያቸውን እንዲንከባከቡ የሚያነሳሳ ተወዳጅ የህፃናት ሙዚቃ። Children's music encouraging nature care and planting flowers.",
      categorySlug: "music",
      videoType: VideoType.LONG_FORM,
      ageBand: AgeBand.PRESCHOOL,
      videoIndex: 2,
      thumbIndex: 2,
      tags: ["አበባ", "ተፈጥሮ", "እንትከል", "የልጆችመዝሙር", "ሙዚቃ", "ethiopia", "green"],
      durationSec: 174,
    },
    {
      title: "የአይኖቼ ማረፊያ | የትምህርት ቤት የልጆች መዝሙር",
      description: "ተማሪዎች በመማሪያ ክፍላቸው ውስጥ በፍቅርና በደስታ አብረው የሚዘምሩት ድንቅ መዝሙር። ትምህርት ቤት የዕውቀትና የጓደኝነት መፍለቂያ መሆኑን የሚያሳይ ጣፋጭ ዜማ። Uplifting classroom song celebrating school, learning, and friendship.",
      categorySlug: "music",
      videoType: VideoType.LONG_FORM,
      ageBand: AgeBand.SCHOOL_AGE,
      videoIndex: 1,
      thumbIndex: 1,
      tags: ["ትምህርት", "የትምህርትቤት", "መዝሙር", "ተማሪዎች", "ጓደኝነት", "school", "music"],
      durationSec: 157,
    },
    {
      title: "ሆያ ሆዬ የልጆች ዝማሬ | ባህላዊ የደስታ ዜማ",
      description: "የኢትዮጵያ ባህላዊ የልጆች የቡሄና የደስታ ዜማ። ባህላችንን ለታዳጊዎች የሚያስተዋውቅ ተወዳጅ ዜማ። Traditional festive song bringing authentic Ethiopian cultural rhythm to life.",
      categorySlug: "music",
      videoType: VideoType.LONG_FORM,
      ageBand: AgeBand.TODDLER,
      videoIndex: 0,
      thumbIndex: 3,
      tags: ["ሆያሆዬ", "ባህል", "መዝሙር", "ቡሄ", "ሙዚቃ"],
      durationSec: 169,
    },
    {
      title: "እጅ ለእጅ ተያይዘን | የጓደኝነት መዝሙር",
      description: "ህፃናት በፍቅርና በመተሳሰብ አብረው እንዲኖሩ የሚያስተምር ዜማ። Harmony, togetherness, and loving kindness sung by cheerful voices.",
      categorySlug: "music",
      videoType: VideoType.LONG_FORM,
      ageBand: AgeBand.PRESCHOOL,
      videoIndex: 1,
      thumbIndex: 4,
      tags: ["ጓደኝነት", "ፍቅር", "መዝሙር", "ልጆች", "ሙዚቃ"],
      durationSec: 157,
    },
    {
      title: "እንቁጣጣሽ ኑ ኑ ኑ | የመስከረም አደይ ዜማ",
      description: "የአዲስ ዓመት መባቻ የመስከረም ብሩህ ወር የህፃናት ዜማ። አበቦች ፈክተዋል! Celebrating Enkutatash (Ethiopian New Year) with joyous melodic energy.",
      categorySlug: "music",
      videoType: VideoType.LONG_FORM,
      ageBand: AgeBand.TODDLER,
      videoIndex: 2,
      thumbIndex: 5,
      tags: ["እንቁጣጣሽ", "መስከረም", "አዲስዓመት", "ዜማ", "ሙዚቃ"],
      durationSec: 174,
    },
    {
      title: "የእንቅልፍ ሰዓት ዜማ | ለህፃናት ጣፋጭ ዜማ",
      description: "ልጆች በሰላምና በእረፍት እንዲተኙ የሚረዳ ረጋ ያለ የህፃናት ማባበያ ዜማ። Soothing Ethiopian lullaby guiding little ones into peaceful, sweet dreams.",
      categorySlug: "music",
      videoType: VideoType.SHORT_FORM,
      ageBand: AgeBand.TODDLER,
      videoIndex: 0,
      thumbIndex: 0,
      tags: ["እንቅልፍ", "ማባበያ", "lullaby", "shorts", "ሙዚቃ"],
      durationSec: 54,
    },
    {
      title: "የደስታ ጭብጨባ መዝሙር | ደስ ሲለን እናጨበጭባለን",
      description: "ደስ ሲለን በእጃችን እናጨበጭባለን! ለልጆች የአካል እንቅስቃሴና ደስታ የሚሰጥ ዜማ። If You're Happy and You Know It translated into bouncy Amharic rhythm.",
      categorySlug: "music",
      videoType: VideoType.SHORT_FORM,
      ageBand: AgeBand.PRESCHOOL,
      videoIndex: 1,
      thumbIndex: 1,
      tags: ["ጭብጨባ", "ደስታ", "shorts", "መዝሙር", "እንቅስቃሴ"],
      durationSec: 46,
    },

    // --- CATEGORY: SHOWS (ትርዒቶች) ---
    {
      title: "የህፃናት ሳይንቲስቶች ትርዒት | አዝናኝ ሙከራዎች",
      description: "በቀላል የቤት ውስጥ እቃዎች የሚሰሩ አስደናቂ የሳይንስ ሙከራዎች! ህፃናት ምርምርንና ግኝትን ይወዳሉ። Hands-on DIY science experiments designed safely for children.",
      categorySlug: "shows",
      videoType: VideoType.LONG_FORM,
      ageBand: AgeBand.SCHOOL_AGE,
      videoIndex: 2,
      thumbIndex: 2,
      tags: ["ሳይንስ", "ሙከራ", "ትርዒት", "ትምህርት", "ሳይንቲስት"],
      durationSec: 174,
    },
    {
      title: "የቀለም ቅብ እና ስዕል ስቱዲዮ | ከልጆች ጋር እንሳል",
      description: "ቀላል እርምጃዎችን በመከተል ውብ አበቦችን፣ ቤቶችንና እንስሳትን መሳል እንማር! Step-by-step drawing and finger painting studio for young creative artists.",
      categorySlug: "shows",
      videoType: VideoType.LONG_FORM,
      ageBand: AgeBand.PRESCHOOL,
      videoIndex: 0,
      thumbIndex: 3,
      tags: ["ስዕል", "ስቱዲዮ", "ቀለም", "ኪነጥበብ", "ትርዒት"],
      durationSec: 169,
    },
    {
      title: "የእንቆቅልሽ ሰዓት | ከልጆች ጋር አብረን እንገምት!",
      description: "«ወዲያ ብሄድ አጥንቴን፤ ወዲህ ብሄድ አጥንቴን»... አስደሳችና አስተዋይ ባህላዊ እንቆቅልሾች ከህፃናት ተወዳዳሪዎች ጋር። Traditional Ethiopian riddles testing wit, memory, and laughter.",
      categorySlug: "shows",
      videoType: VideoType.LONG_FORM,
      ageBand: AgeBand.SCHOOL_AGE,
      videoIndex: 1,
      thumbIndex: 4,
      tags: ["እንቆቅልሽ", "ግምት", "ጨዋታ", "ትርዒት", "ባህል"],
      durationSec: 157,
    },
    {
      title: "የወረቀት አሻንጉሊት አሰራር | Origami for Kids",
      description: "በቀለማት ያሸበረቁ ወረቀቶችን በማጠፍ ጀልባ፣ አውሮፕላን እና ዳክዬ መስራት! Origami and papercraft adventures improving fine motor skills and creativity.",
      categorySlug: "shows",
      videoType: VideoType.LONG_FORM,
      ageBand: AgeBand.SCHOOL_AGE,
      videoIndex: 2,
      thumbIndex: 5,
      tags: ["ወረቀት", "አሻንጉሊት", "ኦሪጋሚ", "ስራ", "ትርዒት"],
      durationSec: 174,
    },
    {
      title: "የተፈጥሮ ዳሰሳ ከልጆች ጋር | የእጽዋት ዓለም",
      description: "ከህፃናት መሪዎች ጋር በጓሮ አትክልት ውስጥ የእጽዋት ቅጠሎችና አበቦች የሚመረመሩበት ትርዒት። Backyard biodiversity exploration discovering plants, bees, and green beauty.",
      categorySlug: "shows",
      videoType: VideoType.LONG_FORM,
      ageBand: AgeBand.PRE_TEEN,
      videoIndex: 0,
      thumbIndex: 0,
      tags: ["ተፈጥሮ", "ዳሰሳ", "እጽዋት", "አትክልት", "ትርዒት"],
      durationSec: 169,
    },
    {
      title: "የስፖርትና የጨዋታ ጊዜ | ጤናማ የአካል ብቃት",
      description: "ህፃናት በቤት ውስጥ ወይም ሜዳ ላይ የሚያደርጓቸው ቀላል የዝላይና የሩጫ ልምምዶች። Dynamic indoor exercise, jumping, and stretching games keeping kids active.",
      categorySlug: "shows",
      videoType: VideoType.SHORT_FORM,
      ageBand: AgeBand.PRESCHOOL,
      videoIndex: 1,
      thumbIndex: 1,
      tags: ["ስፖርት", "አካልብቃት", "ዝላይ", "shorts", "ጤና"],
      durationSec: 50,
    },
    {
      title: "አስማታዊ የጣት አሻራ ስዕሎች | አጭር ትርዒት",
      description: "የጣት አሻራችንን በቀለም ነክረን እንዴት ዶሮና ጥንቸል መሳል እንደምንችል የሚያሳይ ድንቅ ፈጣን ስራ። Making animals out of colorful ink fingerprints in 40 seconds.",
      categorySlug: "shows",
      videoType: VideoType.SHORT_FORM,
      ageBand: AgeBand.TODDLER,
      videoIndex: 2,
      thumbIndex: 2,
      tags: ["ጣት", "አሻራ", "ስዕል", "shorts", "ትርዒት"],
      durationSec: 40,
    },
  ];

  console.log(`Writing ${videoCatalog.length} curated videos into database...`);

  let createdCount = 0;
  for (const item of videoCatalog) {
    const categoryId = catMap.get(item.categorySlug.toLowerCase()) || categories[0]?.id;
    const videoKey = uploadedVideoKeys[item.videoIndex];
    const thumbUrl = uploadedThumbUrls[item.thumbIndex];
    const videoId = randomUUID();

    await prisma.video.create({
      data: {
        id: videoId,
        creatorId: creator.id,
        categoryId: categoryId,
        title: item.title,
        description: item.description,
        videoType: item.videoType,
        ageBand: item.ageBand,
        language: "am",
        tags: item.tags,
        status: VideoStatus.PUBLISHED,
        monetization: MonetizationType.FREE,
        thumbnailUrl: thumbUrl,
        originalStorageKey: videoKey,
        durationSec: item.durationSec,
        publishedAt: new Date(Date.now() - Math.floor(Math.random() * 86400000 * 14)), // Staggered over past 14 days
        processingJobs: {
          create: {
            status: "COMPLETED",
          },
        },
      },
    });

    createdCount++;
  }

  // Also fix any existing un-categorized videos
  const uncategorized = await prisma.video.findMany({
    where: { categoryId: null },
  });
  if (uncategorized.length > 0) {
    console.log(`Fixing ${uncategorized.length} uncategorized videos...`);
    const defaultCatId = catMap.get("tales") || categories[0]?.id;
    for (const v of uncategorized) {
      await prisma.video.update({
        where: { id: v.id },
        data: {
          categoryId: defaultCatId,
          status: VideoStatus.PUBLISHED,
          thumbnailUrl: v.thumbnailUrl || uploadedThumbUrls[0],
          originalStorageKey: v.originalStorageKey || uploadedVideoKeys[0],
        },
      });
    }
  }

  const finalTotal = await prisma.video.count();
  const publishedCount = await prisma.video.count({ where: { status: "PUBLISHED" } });
  const longFormCount = await prisma.video.count({ where: { videoType: "LONG_FORM", status: "PUBLISHED" } });
  const shortFormCount = await prisma.video.count({ where: { videoType: "SHORT_FORM", status: "PUBLISHED" } });

  console.log(`=== SEED COMPLETE! ===`);
  console.log(`Newly created: ${createdCount} videos`);
  console.log(`Total in database: ${finalTotal}`);
  console.log(`Published total: ${publishedCount} (Long Form: ${longFormCount}, Shorts: ${shortFormCount})`);
}

main()
  .catch((e) => {
    console.error("Seed error:", e);
    process.exit(1);
  })
  .finally(() => prisma.$disconnect());
