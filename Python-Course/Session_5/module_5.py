# from collections import Counter
import os
from pathlib import Path
from random import choice, seed
from typing import List, Union

# import requests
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
    pass


def task_3(url: str):
    pass


def task_4(data: List[Union[int, str, float]]):
    pass


def task_5():
    pass
