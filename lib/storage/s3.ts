import { S3Client } from '@aws-sdk/client-s3'

export const leaveDocumentsBucket = 'leave-documents'

// Profile photos live in the same private bucket under a dedicated key prefix.
export const profilePhotoPrefix = 'profile-photos'

let client: S3Client | undefined

export function getStorageClient() {
  const { AWS_ACCESS_KEY_ID, AWS_SECRET_ACCESS_KEY, AWS_ENDPOINT_URL_S3, AWS_REGION } = process.env

  if (!AWS_ACCESS_KEY_ID || !AWS_SECRET_ACCESS_KEY || !AWS_ENDPOINT_URL_S3 || !AWS_REGION) {
    throw new Error('Neon Object Storage environment variables are not configured.')
  }

  client ??= new S3Client({
    region: AWS_REGION,
    endpoint: AWS_ENDPOINT_URL_S3,
    forcePathStyle: true,
    credentials: {
      accessKeyId: AWS_ACCESS_KEY_ID,
      secretAccessKey: AWS_SECRET_ACCESS_KEY,
    },
  })

  return client
}
