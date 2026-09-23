import requests

BASE_URL = "https://jsonplaceholder.typicode.com"


def test_user_with_posts(provide_posts_data):
    created_posts = []

    for post in provide_posts_data:
        response = requests.post(f"{BASE_URL}/posts", json=post)

        assert response.status_code == 201

        created_post = response.json()

        assert created_post["userId"] == 3
        assert created_post["title"] == post["title"]
        assert created_post["body"] == post["body"]

        created_posts.append(created_post)

    user_3_posts = [post for post in created_posts if post["userId"] == 3]

    assert len(user_3_posts) == 10


def test_data_is_presented_between_staging_raw(list_gcs_blobs, list_aws_blobs):
    assert (
        len(list_gcs_blobs) > 0
    ), "No data found in GCP bucket for the specified date."

    assert (
        len(list_aws_blobs) > 0
    ), "No data found in AWS S3 bucket for the specified date."
