-- Migration: Advanced career schema for CareerMind
-- Adds normalized skill tracking, internships, recommendations, resume feedback, and activity logs.

-- 1) User profile enhancements
ALTER TABLE "User"
  ADD COLUMN IF NOT EXISTS "username" TEXT,
  ADD COLUMN IF NOT EXISTS "phone_number" TEXT,
  ADD COLUMN IF NOT EXISTS "college_name" TEXT,
  ADD COLUMN IF NOT EXISTS "graduation_year" INTEGER;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conname = 'User_graduation_year_check'
  ) THEN
    ALTER TABLE "User"
      ADD CONSTRAINT "User_graduation_year_check"
      CHECK ("graduation_year" IS NULL OR ("graduation_year" >= 1900 AND "graduation_year" <= 2100));
  END IF;
END $$;

CREATE UNIQUE INDEX IF NOT EXISTS "User_username_key" ON "User"("username");

-- 2) Project portfolio enhancements
ALTER TABLE "Project"
  ADD COLUMN IF NOT EXISTS "tech_stack" TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
  ADD COLUMN IF NOT EXISTS "github_link" TEXT;

-- 3) New enums
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'ProficiencyLevel') THEN
    CREATE TYPE "ProficiencyLevel" AS ENUM ('BEGINNER', 'INTERMEDIATE', 'ADVANCED');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'InternshipStatus') THEN
    CREATE TYPE "InternshipStatus" AS ENUM ('APPLIED', 'INTERVIEW', 'REJECTED', 'SELECTED');
  END IF;
END $$;

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'RecommendationType') THEN
    CREATE TYPE "RecommendationType" AS ENUM ('SKILL_TO_LEARN', 'JOB_TO_APPLY', 'PROJECT_TO_BUILD', 'RESUME_IMPROVEMENT', 'INTERVIEW_PREP');
  END IF;
END $$;

-- 4) Normalized skills model
CREATE TABLE IF NOT EXISTS "Skills" (
  "id" TEXT NOT NULL,
  "name" TEXT NOT NULL,
  "category" TEXT,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL,

  CONSTRAINT "Skills_pkey" PRIMARY KEY ("id")
);

CREATE UNIQUE INDEX IF NOT EXISTS "Skills_name_key" ON "Skills"("name");

CREATE TABLE IF NOT EXISTS "UserSkills" (
  "id" TEXT NOT NULL,
  "userId" TEXT NOT NULL,
  "skillDefinitionId" TEXT NOT NULL,
  "proficiency" "ProficiencyLevel" NOT NULL,
  "years_experience" INTEGER,
  "last_used_at" TIMESTAMP(3),
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL,

  CONSTRAINT "UserSkills_pkey" PRIMARY KEY ("id")
);

CREATE UNIQUE INDEX IF NOT EXISTS "UserSkills_userId_skillDefinitionId_key" ON "UserSkills"("userId", "skillDefinitionId");
CREATE INDEX IF NOT EXISTS "UserSkills_skillDefinitionId_idx" ON "UserSkills"("skillDefinitionId");
CREATE INDEX IF NOT EXISTS "UserSkills_userId_proficiency_idx" ON "UserSkills"("userId", "proficiency");

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conname = 'UserSkills_userId_fkey'
  ) THEN
    ALTER TABLE "UserSkills"
      ADD CONSTRAINT "UserSkills_userId_fkey"
      FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conname = 'UserSkills_skillDefinitionId_fkey'
  ) THEN
    ALTER TABLE "UserSkills"
      ADD CONSTRAINT "UserSkills_skillDefinitionId_fkey"
      FOREIGN KEY ("skillDefinitionId") REFERENCES "Skills"("id") ON DELETE CASCADE ON UPDATE CASCADE;
  END IF;
END $$;

-- 5) Internship applications
CREATE TABLE IF NOT EXISTS "Internships" (
  "id" TEXT NOT NULL,
  "userId" TEXT NOT NULL,
  "company_name" TEXT NOT NULL,
  "role" TEXT NOT NULL,
  "status" "InternshipStatus" NOT NULL DEFAULT 'APPLIED',
  "applied_date" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "location" TEXT,
  "job_url" TEXT,
  "notes" TEXT,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL,

  CONSTRAINT "Internships_pkey" PRIMARY KEY ("id")
);

CREATE INDEX IF NOT EXISTS "Internships_userId_status_idx" ON "Internships"("userId", "status");
CREATE INDEX IF NOT EXISTS "Internships_userId_applied_date_idx" ON "Internships"("userId", "applied_date");

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conname = 'Internships_userId_fkey'
  ) THEN
    ALTER TABLE "Internships"
      ADD CONSTRAINT "Internships_userId_fkey"
      FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
  END IF;
END $$;

-- 6) AI recommendations
CREATE TABLE IF NOT EXISTS "Recommendations" (
  "id" TEXT NOT NULL,
  "userId" TEXT NOT NULL,
  "type" "RecommendationType" NOT NULL,
  "title" TEXT NOT NULL,
  "description" TEXT NOT NULL,
  "skills_to_learn" TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
  "jobs_to_apply" TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
  "score" DOUBLE PRECISION,
  "metadata" JSONB,
  "is_actioned" BOOLEAN NOT NULL DEFAULT FALSE,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt" TIMESTAMP(3) NOT NULL,

  CONSTRAINT "Recommendations_pkey" PRIMARY KEY ("id")
);

CREATE INDEX IF NOT EXISTS "Recommendations_userId_type_createdAt_idx" ON "Recommendations"("userId", "type", "createdAt");
CREATE INDEX IF NOT EXISTS "Recommendations_userId_is_actioned_idx" ON "Recommendations"("userId", "is_actioned");

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conname = 'Recommendations_userId_fkey'
  ) THEN
    ALTER TABLE "Recommendations"
      ADD CONSTRAINT "Recommendations_userId_fkey"
      FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
  END IF;
END $$;

-- 7) Resume feedback system
CREATE TABLE IF NOT EXISTS "ResumeFeedback" (
  "id" TEXT NOT NULL,
  "userId" TEXT NOT NULL,
  "resume_id" TEXT,
  "score" INTEGER NOT NULL,
  "summary" TEXT,
  "suggestions" TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
  "improvements" TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

  CONSTRAINT "ResumeFeedback_pkey" PRIMARY KEY ("id"),
  CONSTRAINT "ResumeFeedback_score_check" CHECK ("score" >= 0 AND "score" <= 100)
);

CREATE INDEX IF NOT EXISTS "ResumeFeedback_userId_createdAt_idx" ON "ResumeFeedback"("userId", "createdAt");
CREATE INDEX IF NOT EXISTS "ResumeFeedback_resume_id_idx" ON "ResumeFeedback"("resume_id");

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conname = 'ResumeFeedback_userId_fkey'
  ) THEN
    ALTER TABLE "ResumeFeedback"
      ADD CONSTRAINT "ResumeFeedback_userId_fkey"
      FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conname = 'ResumeFeedback_resume_id_fkey'
  ) THEN
    ALTER TABLE "ResumeFeedback"
      ADD CONSTRAINT "ResumeFeedback_resume_id_fkey"
      FOREIGN KEY ("resume_id") REFERENCES "Resume"("id") ON DELETE SET NULL ON UPDATE CASCADE;
  END IF;
END $$;

-- 8) Optional advanced analytics / activity logs
CREATE TABLE IF NOT EXISTS "ActivityLog" (
  "id" TEXT NOT NULL,
  "userId" TEXT NOT NULL,
  "activity_type" TEXT NOT NULL,
  "entity_type" TEXT,
  "entity_id" TEXT,
  "metadata" JSONB,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

  CONSTRAINT "ActivityLog_pkey" PRIMARY KEY ("id")
);

CREATE INDEX IF NOT EXISTS "ActivityLog_userId_createdAt_idx" ON "ActivityLog"("userId", "createdAt");
CREATE INDEX IF NOT EXISTS "ActivityLog_activity_type_createdAt_idx" ON "ActivityLog"("activity_type", "createdAt");

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conname = 'ActivityLog_userId_fkey'
  ) THEN
    ALTER TABLE "ActivityLog"
      ADD CONSTRAINT "ActivityLog_userId_fkey"
      FOREIGN KEY ("userId") REFERENCES "User"("id") ON DELETE CASCADE ON UPDATE CASCADE;
  END IF;
END $$;
