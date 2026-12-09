#!/bin/bash

IN_BUCKET="${IN_BUCKET:-face-recognition-in-bucket}"
OUT_BUCKET="${OUT_BUCKET:-face-recognition-out-bucket}"
IMAGE_DIR="test_images"
RESULT_DIR="output"
TIMEOUT_SECONDS=60

# The Lambda stores the result as <image file name>.json in the out bucket

upload_image()
{
    local image_path="$1"

    aws s3 cp "$image_path" "s3://$IN_BUCKET/$(basename "$image_path")" --quiet
}

remove_old_result()
{
    local result_key="$1"

    aws s3 rm "s3://$OUT_BUCKET/$result_key" --quiet
}

wait_for_result()
{
    local result_key="$1"
    local waited=0

    until aws s3api head-object --bucket "$OUT_BUCKET" --key "$result_key" > /dev/null 2>&1
    do
        if [ "$waited" -ge "$TIMEOUT_SECONDS" ]
        then
            echo "Timeout: no result for $result_key"
            return 1
        fi

        sleep 2
        waited=$((waited + 2))
    done
}

show_result()
{
    local result_key="$1"
    local result_path="$RESULT_DIR/$result_key"
    local found=0

    mkdir -p "$RESULT_DIR"
    aws s3 cp "s3://$OUT_BUCKET/$result_key" "$result_path" --quiet

    while IFS=$'\t' read -r name confidence
    do
        printf "  %-25s %6.2f%%\n" "$name" "$confidence"
        found=1
    done < <(jq -r '.CelebrityFaces[] | "\(.Name)\t\(.MatchConfidence)"' "$result_path")

    if [ "$found" -eq 0 ]
    then
        echo "  No celebrity recognized"
    fi
}

main()
{
    local images=("$@")
    local processed=0

    for tool in aws jq
    do
        if ! command -v "$tool" > /dev/null
        then
            echo "Missing tool: $tool"
            exit 1
        fi
    done

    if [ ${#images[@]} -eq 0 ]
    then
        images=("$IMAGE_DIR"/*.jpg "$IMAGE_DIR"/*.jpeg "$IMAGE_DIR"/*.png)
    fi

    for image_path in "${images[@]}"
    do
        [ -f "$image_path" ] || continue

        local result_key
        result_key="$(basename "$image_path").json"

        echo "Testing $image_path"
        remove_old_result "$result_key"
        upload_image "$image_path"

        if wait_for_result "$result_key"
        then
            show_result "$result_key"
        fi

        processed=$((processed + 1))
    done

    if [ "$processed" -eq 0 ]
    then
        echo "No images found in $IMAGE_DIR"
        exit 1
    fi
}

main "$@"