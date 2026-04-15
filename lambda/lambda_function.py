import boto3
import json
import logging
import os
import pymysql

logger = logging.getLogger()
logger.setLevel(logging.INFO)

def lambda_handler(event, context):
    secret_id = event["SecretId"]
    token = event["ClientRequestToken"]
    step = event["Step"]

    client = boto3.client("secretsmanager")

    metadata = client.describe_secret(SecretId=secret_id)
    versions = metadata.get("VersionIdsToStages", {})

    if token not in versions:
        raise ValueError(f"Token {token} is not associated with secret {secret_id}")

    if step == "createSecret":
        create_secret(client, secret_id, token)
    elif step == "setSecret":
        set_secret(client, secret_id, token)
    elif step == "testSecret":
        test_secret(client, secret_id, token)
    elif step == "finishSecret":
        finish_secret(client, secret_id, token)
    else:
        raise ValueError(f"Invalid step: {step}")

def create_secret(client, secret_id, token):
    try:
        client.get_secret_value(SecretId=secret_id, VersionId=token, VersionStage="AWSPENDING")
        logger.info("Secret already exists for token %s", token)
        return
    except client.exceptions.ResourceNotFoundException:
        pass

    current = json.loads(
        client.get_secret_value(SecretId=secret_id, VersionStage="AWSCURRENT")["SecretString"]
    )

    new_password = json.loads(
        client.get_random_password(
            PasswordLength=24,
            ExcludeCharacters='"@/\\ ',
        )["RandomPassword"]
    ) if False else client.get_random_password(
        PasswordLength=24,
        ExcludeCharacters='"@/\\ ',
    )["RandomPassword"]

    current["password"] = new_password

    client.put_secret_value(
        SecretId=secret_id,
        ClientRequestToken=token,
        SecretString=json.dumps(current),
        VersionStages=["AWSPENDING"],
    )


def set_secret(client, secret_id, token):
    pending = json.loads(
        client.get_secret_value(SecretId=secret_id, VersionId=token, VersionStage="AWSPENDING")["SecretString"]
    )
    current = json.loads(
        client.get_secret_value(SecretId=secret_id, VersionStage="AWSCURRENT")["SecretString"]
    )

    connection = _get_connection(current)
    try:
        with connection.cursor() as cursor:
            cursor.execute(
                "ALTER USER %s@'%%' IDENTIFIED BY %s",
                (pending["username"], pending["password"]),
            )
        connection.commit()
    finally:
        connection.close()


def test_secret(client, secret_id, token):
    pending = json.loads(
        client.get_secret_value(SecretId=secret_id, VersionId=token, VersionStage="AWSPENDING")["SecretString"]
    )
    connection = _get_connection(pending)
    connection.close()


def finish_secret(client, secret_id, token):
    metadata = client.describe_secret(SecretId=secret_id)
    current_version = next(
        version
        for version, stages in metadata["VersionIdsToStages"].items()
        if "AWSCURRENT" in stages
    )

    client.update_secret_version_stage(
        SecretId=secret_id,
        VersionStage="AWSCURRENT",
        MoveToVersionId=token,
        RemoveFromVersionId=current_version,
    )


def _get_connection(credentials: dict):
    return pymysql.connect(
        host=os.environ["DB_HOST"],
        user=credentials["username"],
        password=credentials["password"],
        db=os.environ["DB_NAME"],
        connect_timeout=5,
    )
