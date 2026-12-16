#!/bin/bash
# Author: Fabian Müller
# Completion Date: 2026-12-16
# Sources: Claude, AWS-Documentation

REGION="us-east-1"
export AWS_DEFAULT_REGION="$REGION"
export LC_NUMERIC=C

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
IMAGE_DIR="$SCRIPT_DIR/test_images"
RESULT_DIR="$SCRIPT_DIR/output"


check_requirements()
{
    for tool in aws jq
    do
        if ! command -v "$tool" > /dev/null
        then
            echo "Missing tool: $tool"
            exit 1
        fi
    done
}

check_credentials()
{
    if ! aws sts get-caller-identity > /dev/null 2>&1
    then
        echo "No valid AWS credentials. Update them from the Learner Lab."
        exit 1
    fi
}

# Bucket names must match the ones created by init.sh
set_bucket_names()
{
    local account_id
    account_id="$(aws sts get-caller-identity --query "Account" --output text)"

    PREFIX="m346-facerec-${account_id}"
    IN_BUCKET="${IN_BUCKET:-${PREFIX}-in-bucket}"
    OUT_BUCKET="${OUT_BUCKET:-${PREFIX}-out-bucket}"
}

collect_images()
{
    if [ $# -gt 0 ]
    then
        for image_path in "$@"
        do
            if [ -f "$image_path" ]
            then
                echo "$image_path"
            else
                echo "File not found: $image_path" >&2
            fi
        done
        return
    fi

    find "$IMAGE_DIR" -maxdepth 1 -type f \
        \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' \) 2> /dev/null | sort
}


remove_old_result()
{
    local result_key="$1"

    aws s3 rm "s3://$OUT_BUCKET/$result_key" --quiet
}

upload_image()
{
    local image_path="$1"

    aws s3 cp "$image_path" "s3://$IN_BUCKET/$(basename "$image_path")" --quiet
}

wait_for_result()
{
    local result_key="$1"

    if ! aws s3api wait object-exists --bucket "$OUT_BUCKET" --key "$result_key"
    then
        echo "FAILED: no result for $result_key"
        return 1
    fi
}

download_result()
{
    local result_key="$1"

    mkdir -p "$RESULT_DIR"
    aws s3 cp "s3://$OUT_BUCKET/$result_key" "$RESULT_DIR/$result_key" --quiet
}

print_result()
{
    local result_path="$RESULT_DIR/$1"
    local faces

    faces="$(jq -r '.recognizedCelebrities[]? | "\(.name)\t\(.matchConfidence)"' "$result_path" | tr -d '\r')"

    if [ -z "$faces" ]
    then
        echo "  No celebrity recognized"
        return
    fi

    while IFS=$'\t' read -r name confidence
    do
        printf "  %-25s %6.2f%%\n" "$name" "$confidence"
    done <<< "$faces"
}

test_image()
{
    local image_path="$1"
    local base_name
    local result_key

    base_name="$(basename "$image_path")"
    base_name="${base_name%.*}"
    result_key="${base_name}-celebrities.json"

    echo "Testing $image_path"
    remove_old_result "$result_key"
    upload_image "$image_path" || return 1
    wait_for_result "$result_key" || return 1
    download_result "$result_key"
    print_result "$result_key"
}

main()
{
    local images
    local passed=0

    check_requirements
    check_credentials
    set_bucket_names
    mapfile -t images < <(collect_images "$@")

    if [ ${#images[@]} -eq 0 ]
    then
        echo "No images found in $IMAGE_DIR"
        exit 1
    fi

    for image_path in "${images[@]}"
    do
        if test_image "$image_path"
        then
            passed=$((passed + 1))
        fi
    done

    echo "Tests passed: $passed of ${#images[@]}"
}

main "$@"