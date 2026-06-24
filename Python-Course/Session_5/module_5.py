import os
import re  # to use regular expressions for text processing
from collections import Counter
from pathlib import Path
from random import choice, seed
from typing import List, Union

import requests

# from requests.exceptions import ConnectionError

# from gensim.utils import simple_preprocess


S5_PATH = Path(os.path.realpath(__file__)).parent

PATH_TO_NAMES = S5_PATH / "names.txt"
PATH_TO_SURNAMES = S5_PATH / "last_names.txt"
PATH_TO_OUTPUT = S5_PATH / "sorted_names_and_surnames.txt"
PATH_TO_TEXT = S5_PATH / "random_text.txt"
PATH_TO_STOP_WORDS = S5_PATH / "stop_words.txt"


def task_1():
    # Set the random seed to ensure reproducible results
    seed(1)

    # Read all names, remove whitespace, and convert to lowercase
    with open(PATH_TO_NAMES, "r", encoding="utf-8") as f:
        # by if we check if there is sth in line
        names = [line.strip().lower() for line in f if line.strip()]

    # Read all surnames, remove whitespace, and convert to lowercase
    with open(PATH_TO_SURNAMES, "r", encoding="utf-8") as f:
        # by if we check if there is sth in line
        surnames = [line.strip().lower() for line in f if line.strip()]

    # Sort names alphabetically
    names.sort()

    # Create the output file and write a random surname for each name
    with open(PATH_TO_OUTPUT, "w", encoding="utf-8") as f:
        for name in names:
            f.write(f"{name} {choice(surnames)}\n")


def task_2(top_k: int):
    # Load stop words
    with open(PATH_TO_STOP_WORDS, "r", encoding="utf-8") as f:
        stop_words = {line.strip().lower() for line in f if line.strip()}

    # Load random_text
    with open(PATH_TO_TEXT, "r", encoding="utf-8") as f:
        # read() the entire file content as a single string
        text = f.read().lower()

    # Extract only alphabetic words
    words = re.findall(r"[a-z]+", text)

    # Remove stop words
    filtered_words = [word for word in words if word not in stop_words]

    # Count frequency
    counts = Counter(filtered_words)

    # Return top_k most common words
    return counts.most_common(top_k)


def task_3(url: str):
    try:
        # Send HTTP request to the given URL
        response = requests.get(url)

        # Raise HTTPError if the response contains an error status (4xx, 5xx)
        response.raise_for_status()

        # Return response if request was successful (status 200)
        return response

    except requests.exceptions.HTTPError as e:
        # Convert HTTPError (e.g. 403, 404) into RequestException
        raise requests.exceptions.RequestException(str(e))

    except requests.exceptions.ConnectionError as e:
        # Convert connection-related errors (no internet, DNS failure, etc.)
        # into RequestException
        raise requests.exceptions.RequestException(str(e))


def task_4(data: List[Union[int, str, float]]):
    # Initialize variable to store the total sum
    total = 0

    # Iterate through each element in the input list
    for item in data:
        try:
            # Try to add the item directly (works for int/float)
            total += item

        except TypeError:
            # If TypeError occurs (e.g. string cannot be added to number),
            # try converting the item to float
            try:
                total += float(item)

            except (ValueError, TypeError):
                # If conversion to float fails, ignore the value
                # (e.g. non-numeric strings like "abc")
                pass

    # Return the final computed sum
    return total


def task_5():
    # Read two values from input and split them
    a, b = input().split()

    try:
        # Convert inputs to float (not int!)
        a = float(a)
        b = float(b)

        # Perform division
        result = a / b

    except ValueError:
        # Triggered when conversion to float fails
        print("Entered value is wrong")

    except ZeroDivisionError:
        # Triggered when dividing by zero
        print("Can't divide by zero")

    else:
        # Runs only if no exception occurs
        print(result)
