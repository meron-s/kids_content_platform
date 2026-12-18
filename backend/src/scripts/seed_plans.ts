import { prisma } from "../config/database";
import { BillingInterval } from "@prisma/client";

async function main() {
  console.log("=== Seeding Initial Subscription Plans ===");

  // Deactivate any legacy Free Tier plan and expire any free tier subscriptions
  await prisma.subscriptionPlan.updateMany({
    where: { OR: [{ slug: "free" }, { priceEtb: 0 }] },
    data: { isActive: false },
  });
  const freePlans = await prisma.subscriptionPlan.findMany({
    where: { OR: [{ slug: "free" }, { priceEtb: 0 }] },
    select: { id: true },
  });
  if (freePlans.length > 0) {
    const freePlanIds = freePlans.map((p) => p.id);
    await prisma.subscription.updateMany({
      where: { planId: { in: freePlanIds } },
      data: { status: "EXPIRED" },
    });
    console.log("✔ Deactivated Free Tier plans & expired any free tier subscriptions");
  }

  const plans = [
    {
      name: "Premium Monthly",
      slug: "premium-monthly",
      description: "Full unlimited access to all educational content, stories, and offline mode.",
      interval: BillingInterval.MONTHLY,
      priceEtb: 99.00,
      priceUsd: 1.99,
      trialDays: 7,
      maxDevices: 3,
      maxChildren: 4,
      features: [
        "Full 1080p HD streaming",
        "Unlimited offline downloads",
        "All exclusive learning packages",
        "Strict parental controls & screen timers",
        "Zero advertisements",
      ],
      isActive: true,
    },
    {
      name: "Premium Quarterly",
      slug: "premium-quarterly",
      description: "Quarterly savings for active learning families.",
      interval: BillingInterval.QUARTERLY,
      priceEtb: 269.00,
      priceUsd: 4.99,
      trialDays: 7,
      maxDevices: 3,
      maxChildren: 4,
      features: [
        "Full 1080p HD streaming",
        "Unlimited offline downloads",
        "All exclusive learning packages",
        "Strict parental controls & screen timers",
        "Zero advertisements",
        "Save 10% compared to monthly",
      ],
      isActive: true,
    },
    {
      name: "Premium Annual",
      slug: "premium-annual",
      description: "Best value for the whole year with maximum child profiles and devices.",
      interval: BillingInterval.ANNUAL,
      priceEtb: 999.00,
      priceUsd: 19.99,
      trialDays: 14,
      maxDevices: 5,
      maxChildren: 6,
      features: [
        "Full 1080p HD streaming",
        "Unlimited offline downloads",
        "All exclusive learning packages",
        "Strict parental controls & screen timers",
        "Zero advertisements",
        "Save over 16% compared to monthly",
        "Priority creator support & workshops",
      ],
      isActive: true,
    },
  ];

  for (const plan of plans) {
    const upserted = await prisma.subscriptionPlan.upsert({
      where: { slug: plan.slug },
      update: {
        name: plan.name,
        description: plan.description,
        interval: plan.interval,
        priceEtb: plan.priceEtb,
        priceUsd: plan.priceUsd,
        trialDays: plan.trialDays,
        maxDevices: plan.maxDevices,
        maxChildren: plan.maxChildren,
        features: plan.features,
        isActive: plan.isActive,
      },
      create: {
        name: plan.name,
        slug: plan.slug,
        description: plan.description,
        interval: plan.interval,
        priceEtb: plan.priceEtb,
        priceUsd: plan.priceUsd,
        trialDays: plan.trialDays,
        maxDevices: plan.maxDevices,
        maxChildren: plan.maxChildren,
        features: plan.features,
        isActive: plan.isActive,
      },
    });

    console.log(`✔ Plan "${upserted.name}" (${upserted.slug}): ${upserted.priceEtb} ETB / ${upserted.interval}`);
  }

  const count = await prisma.subscriptionPlan.count();
  console.log(`=== Subscription Plans Seed Complete! Total Plans in DB: ${count} ===`);

  await prisma.$disconnect();
}

main().catch((err) => {
  console.error("❌ Seeding plans failed:", err);
  process.exit(1);
});
