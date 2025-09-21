#!/bin/bash

# -----------------------------
# CONFIG — EDIT THESE VALUES
# -----------------------------
PROJECT_ID="warm-physics-472812-i2"  # Replace with your new GCP project ID
REGION="asia-south1"
BUCKET_NAME="gs://${PROJECT_ID}-legal-docs"
SA_NAME="simplifier-backend-sa"
SQL_INSTANCE="legal-sql"
SQL_USER="postgres"
SQL_PASS="YourStrongPassword"
# -----------------------------

echo "✅ Setting project"
gcloud config set project $PROJECT_ID

echo "✅ Enabling required APIs"
gcloud services enable run.googleapis.com storage.googleapis.com cloudbuild.googleapis.com documentai.googleapis.com aiplatform.googleapis.com sqladmin.googleapis.com identitytoolkit.googleapis.com apigateway.googleapis.com iam.googleapis.com monitoring.googleapis.com logging.googleapis.com secretmanager.googleapis.com

echo "✅ Creating service account"
gcloud iam service-accounts create $SA_NAME \
  --display-name="Simplifier Backend SA"

SA_EMAIL="$SA_NAME@$PROJECT_ID.iam.gserviceaccount.com"
echo "Service account email: $SA_EMAIL"

echo "✅ Adding IAM roles to service account"
gcloud projects add-iam-policy-binding $PROJECT_ID --member="serviceAccount:$SA_EMAIL" --role="roles/run.invoker"
gcloud projects add-iam-policy-binding $PROJECT_ID --member="serviceAccount:$SA_EMAIL" --role="roles/storage.objectAdmin"
gcloud projects add-iam-policy-binding $PROJECT_ID --member="serviceAccount:$SA_EMAIL" --role="roles/aiplatform.user"
gcloud projects add-iam-policy-binding $PROJECT_ID --member="serviceAccount:$SA_EMAIL" --role="roles/documentai.apiUser"
gcloud projects add-iam-policy-binding $PROJECT_ID --member="serviceAccount:$SA_EMAIL" --role="roles/cloudsql.client"
gcloud projects add-iam-policy-binding $PROJECT_ID --member="serviceAccount:$SA_EMAIL" --role="roles/secretmanager.secretAccessor"

echo "✅ Creating Cloud Storage bucket"
gsutil mb -l $REGION $BUCKET_NAME
gsutil uniformbucketlevelaccess set on $BUCKET_NAME

echo "✅ Creating Cloud SQL Postgres instance"
gcloud sql instances create $SQL_INSTANCE \
  --database-version=POSTGRES_15 \
  --tier=db-f1-micro \
  --region=$REGION
gcloud sql users set-password $SQL_USER --instance=$SQL_INSTANCE --password="$SQL_PASS"

echo "✅ Creating secret for DB password"
echo -n "$SQL_PASS" | gcloud secrets create DB_PASSWORD --data-file=- --replication-policy="automatic"
gcloud secrets add-iam-policy-binding DB_PASSWORD --member="serviceAccount:$SA_EMAIL" --role="roles/secretmanager.secretAccessor"

echo "✅ Building Docker image and deploying to Cloud Run"
gcloud builds submit --tag gcr.io/$PROJECT_ID/legal-simplifier
gcloud run deploy legal-simplifier \
  --image gcr.io/$PROJECT_ID/legal-simplifier \
  --platform managed \
  --region $REGION \
  --allow-unauthenticated \
  --add-cloudsql-instances $PROJECT_ID:$REGION:$SQL_INSTANCE \
  --set-env-vars "BUCKET_NAME=${BUCKET_NAME},DB_INSTANCE=${PROJECT_ID}:${REGION}:${SQL_INSTANCE},DB_USER=${SQL_USER},DB_PASS=${SQL_PASS}"