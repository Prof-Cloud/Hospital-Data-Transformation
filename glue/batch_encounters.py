"""Glue job: reads Synthea encounters.csv files from the raw bucket and writes de-identified JSON lines to the curated bucket.
Only new files are read on each run, because job bookmarks are turned on. Patient and visit IDs are replaced by salted hashes.
"""
import sys

import boto3
from awsglue.context import GlueContext
from awsglue.job import Job
from awsglue.utils import getResolvedOptions
from pyspark.context import SparkContext
from pyspark.sql import functions as F

args = getResolvedOptions(sys.argv, ["JOB_NAME", "raw_bucket", "curated_bucket", "salt_secret_id"])
glue_context = GlueContext(SparkContext.getOrCreate())
job = Job(glue_context)
job.init(args["JOB_NAME"], args)

salt = boto3.client("secretsmanager").get_secret_value(SecretId=args["salt_secret_id"])["SecretString"]

frame = glue_context.create_dynamic_frame.from_options(
    connection_type="s3",
    connection_options={"paths": [f"s3://{args['raw_bucket']}/batch/encounters/"], "recurse": True},
    format="csv",
    format_options={"withHeader": True},
    transformation_ctx="encounters",
)
data = frame.toDF()

if data.count() > 0:
    data = data.toDF(*[name.lower() for name in data.columns])
    curated = (
        data.withColumn("patient_hash", F.sha2(F.concat(F.lit(salt), F.col("patient")), 256))
        .withColumn("visit_id", F.sha2(F.concat(F.lit(salt), F.col("id")), 256))
        .withColumn("facility_code", F.col("organization"))
        .withColumn("admit_date", F.substring("start", 1, 10))
        .withColumn("discharge_date", F.substring("stop", 1, 10))
        .withColumn("diagnosis_code", F.col("reasoncode"))
        .withColumn("patient_class", F.col("encounterclass"))
        .withColumn("ingest_date", F.current_date().cast("string"))
        .select(
            "patient_hash", "visit_id", "facility_code", "admit_date",
            "discharge_date", "diagnosis_code", "patient_class", "ingest_date",
        )
    )
    curated.write.mode("append").partitionBy("ingest_date").json(f"s3://{args['curated_bucket']}/patient_visits/")

job.commit()
