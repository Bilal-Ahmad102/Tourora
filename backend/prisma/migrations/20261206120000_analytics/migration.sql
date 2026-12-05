-- CreateTable
CREATE TABLE "analytics_logs" (
    "id" TEXT NOT NULL,
    "userId" TEXT NOT NULL,
    "destinationId" TEXT NOT NULL,
    "liked" BOOLEAN NOT NULL DEFAULT false,
    "timeSpentSeconds" INTEGER NOT NULL,
    "visitedPois" TEXT[] DEFAULT ARRAY[]::TEXT[],
    "navigationMode" TEXT NOT NULL,
    "device" TEXT NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "analytics_logs_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "destination_likes" (
    "userId" TEXT NOT NULL,
    "destinationId" TEXT NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "destination_likes_pkey" PRIMARY KEY ("userId","destinationId")
);

-- CreateIndex
CREATE INDEX "analytics_logs_destinationId_idx" ON "analytics_logs"("destinationId");

-- CreateIndex
CREATE INDEX "analytics_logs_userId_idx" ON "analytics_logs"("userId");

-- AddForeignKey
ALTER TABLE "analytics_logs" ADD CONSTRAINT "analytics_logs_userId_fkey" FOREIGN KEY ("userId") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "destination_likes" ADD CONSTRAINT "destination_likes_userId_fkey" FOREIGN KEY ("userId") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

