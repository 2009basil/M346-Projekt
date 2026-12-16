/*
Project: M346 - Face Recognition Service
File: index.js for Lambda function
Author: Basil Koller
Date: 2026-12-09
Sources: Node.js website and Gemini
*/

import { RekognitionClient, RecognizeCelebritiesCommand } from "@aws-sdk/client-rekognition";
import { S3Client, PutObjectCommand } from "@aws-sdk/client-s3";

// Initialize clients (region is taken automatically from the Lambda environment)
const rekognitionClient = new RekognitionClient({});
const s3Client = new S3Client({});

// Read target bucket from environment variable (set by init.sh)
const OUT_BUCKET = process.env.OUT_BUCKET;

export const handler = async (event) => {
  if (!OUT_BUCKET) {
    throw new Error("Environment variable OUT_BUCKET is not set.");
  }

  // Process every S3 record in the event array
  for (const record of event.Records ?? []) {
    const inBucket = record.s3?.bucket?.name;
    // S3 keys in the event are URL-encoded (e.g. spaces as '+' or '%20')
    const rawKey = record.s3?.object?.key;

    if (!inBucket || !rawKey) {
      console.warn("Skipped invalid S3 record:", record);
      continue;
    }

    const objectKey = decodeURIComponent(rawKey.replace(/\+/g, " "));
    console.log(`Analyzing image '${objectKey}' from bucket '${inBucket}'...`);

    try {
      // 1. Recognize celebrities with Amazon Rekognition
      const recognizeCommand = new RecognizeCelebritiesCommand({
        Image: {
          S3Object: {
            Bucket: inBucket,
            Name: objectKey,
          },
        },
      });

      const analysisResult = await rekognitionClient.send(recognizeCommand);
      const celebrities = analysisResult.CelebrityFaces ?? [];

      // 2. Print names and MatchConfidence to the console (CloudWatch Logs)
      if (celebrities.length === 0) {
        console.log(`No celebrities recognized in '${objectKey}'.`);
      } else {
        console.log(`Recognized celebrities in '${objectKey}':`);
        for (const celeb of celebrities) {
          const name = celeb.Name ?? "Unknown";
          const confidence =
            typeof celeb.MatchConfidence === "number"
              ? `${celeb.MatchConfidence.toFixed(2)}%`
              : "n/a";
          console.log(` - ${name} (MatchConfidence: ${confidence})`);
        }
      }

      // 3. Save the full result as a JSON file in the out bucket
      const outputPayload = {
        sourceBucket: inBucket,
        sourceKey: objectKey,
        analyzedAt: new Date().toISOString(),
        celebrityCount: celebrities.length,
        recognizedCelebrities: celebrities.map((c) => ({
          name: c.Name,
          matchConfidence: c.MatchConfidence,
          id: c.Id,
          urls: c.Urls,
        })),
        fullRekognitionResponse: analysisResult,
      };

      const outKey = `${objectKey.replace(/\.[^/.]+$/, "")}-celebrities.json`;

      const putCommand = new PutObjectCommand({
        Bucket: OUT_BUCKET,
        Key: outKey,
        Body: JSON.stringify(outputPayload, null, 2),
        ContentType: "application/json",
      });

      await s3Client.send(putCommand);
      console.log(`Analysis result saved to s3://${OUT_BUCKET}/${outKey}`);
    } catch (err) {
      console.error(`Error while processing '${objectKey}':`, err);
      throw err;
    }
  }

  return {
    statusCode: 200,
    body: JSON.stringify({ message: "Face recognition completed successfully." }),
  };
};