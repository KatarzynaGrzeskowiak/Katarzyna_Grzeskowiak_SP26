# from collections import defaultdict as dd
# from itertools import product
from typing import Any, Dict, List, Tuple


def task_1(data_1: Dict[str, int], data_2: Dict[str, int]):
    pass


def task_2():
    pass


def task_3(data: Dict[Any, List[str]]):
    pass


def task_4(data: Dict[str, int]):
    pass


def task_5(data: List[Tuple[Any, Any]]) -> Dict[str, List[int]]:
    pass


def task_6(data: List[Any]):
    pass


def task_7(words: [List[str]]) -> str:
    if not words:
        return ""

    prefix = words[0]

    for word in words[1:]:
        while not word.startswith(prefix):
            prefix = prefix[:-1]

            if not prefix:
                return ""

    return prefix


def task_8(haystack: str, needle: str) -> int:
    pass
