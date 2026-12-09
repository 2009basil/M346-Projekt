/*
Projekt: M346 - Face Recognition Service
Datei: index.js für Lambda Function
Autor: Basil Koller
Datum: 2026-12-09
Quellen: NodeJS Website und Gemini
*/

import { RekognitionClient, RecognizeCelebritiesCommand } from "@aws-sdk/client-rekognition";
import { S3Client, PutObjectCommand } from "@aws-sdk/client-s3";

// Clients initialisieren (Region wird automatisch aus der Lambda-Umgebung übernommen)
const rekognitionClient = new RekognitionClient({});
const s3Client = new S3Client({});

// Ziel-Bucket aus Umgebungsvariable lesen (falls nicht gesetzt, Fallback nutzen)
const OUT_BUCKET = process.env.OUT_BUCKET;

export const handler = async (event, context) => {
  console.log("Kontext:", JSON.stringify(context, null, 2));
  console.log("Auslösendes Event:", JSON.stringify(event, null, 2));

  if (!OUT_BUCKET) {
    throw new Error("Umgebungsvariable OUT_BUCKET ist nicht gesetzt.");
  }

  // Jedes S3-Ereignis im Event-Array verarbeiten
  for (const record of event.Records ?? []) {
    const inBucket = record.s3?.bucket?.name;
    // S3-Keys im Event sind URL-kodiert (z. B. Leerzeichen als '+' oder '%20')
    const rawKey = record.s3?.object?.key;

    if (!inBucket || !rawKey) {
      console.warn("Ungültiger S3-Record übersprungen:", record);
      continue;
    }

    const objectKey = decodeURIComponent(rawKey.replace(/\+/g, " "));
    console.log(`Analysiere Bild '${objectKey}' aus Bucket '${inBucket}'...`);

    try {
      // 1. Bekannte Persönlichkeiten über Amazon Rekognition erkennen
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

      // 2. Namen und MatchConfidence übersichtlich auf der Konsole (CloudWatch Logs) ausgeben
      if (celebrities.length === 0) {
        console.log(`Keine bekannten Persönlichkeiten auf '${objectKey}' erkannt.`);
      } else {
        console.log(`Erkannte Persönlichkeiten auf '${objectKey}':`);
        for (const celeb of celebrities) {
          const name = celeb.Name ?? "Unbekannt";
          const confidence =
            typeof celeb.MatchConfidence === "number"
              ? `${celeb.MatchConfidence.toFixed(2)}%`
              : "n/a";
          console.log(` - ${name} (MatchConfidence: ${confidence})`);
        }
      }

      // 3. Vollständiges Ergebnis als JSON-Datei im Out-Bucket speichern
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
      console.log(`Analyseergebnis gespeichert unter s3://${OUT_BUCKET}/${outKey}`);
    } catch (err) {
      console.error(`Fehler bei der Verarbeitung von '${objectKey}':`, err);
      throw err;
    }
  }

  return {
    statusCode: 200,
    body: JSON.stringify({ message: "Face Recognition erfolgreich abgeschlossen." }),
  };
};
 