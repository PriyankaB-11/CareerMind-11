import { getServerSession } from "next-auth";
import { NextResponse } from "next/server";
import { z } from "zod";
import { errorResponse, internalApiError, isMalformedJsonError } from "@/lib/api-error";
import { authOptions } from "@/lib/auth";
import { prisma } from "@/lib/prisma";

const createTargetCompanySchema = z.object({
  name: z.string().min(2).max(120),
  role: z.string().trim().max(120).optional().or(z.literal("")),
});

export async function POST(request: Request) {
  const session = await getServerSession(authOptions);
  if (!session?.user?.id) {
    return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
  }

  try {
    const body = await request.json();
    const parsed = createTargetCompanySchema.safeParse(body);

    if (!parsed.success) {
      return NextResponse.json({ error: "Invalid payload" }, { status: 400 });
    }

    const company = await prisma.targetCompany.create({
      data: {
        userId: session.user.id,
        name: parsed.data.name.trim(),
        role: parsed.data.role?.trim() || null,
      },
    });

    return NextResponse.json(company);
  } catch (error) {
    if (isMalformedJsonError(error)) {
      return errorResponse("Malformed JSON body", 400);
    }

    return internalApiError("target company create failed", error, "Failed to add target company");
  }
}

export async function GET() {
  const session = await getServerSession(authOptions);
  if (!session?.user?.id) {
    return NextResponse.json({ error: "Unauthorized" }, { status: 401 });
  }

  try {
    const companies = await prisma.targetCompany.findMany({
      where: { userId: session.user.id },
      orderBy: { createdAt: "desc" },
    });

    return NextResponse.json(companies);
  } catch (error) {
    return internalApiError("target company fetch failed", error, "Failed to load target companies");
  }
}
