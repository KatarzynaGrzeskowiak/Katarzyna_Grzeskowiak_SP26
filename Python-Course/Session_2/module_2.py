# from collections import defaultdict as dd
# from itertools import product
from typing import Any, Dict, List, Tuple


def task_1(data_1: Dict[str, int], data_2: Dict[str, int]):
    for key in data_2:
        if key in data_1:
            data_1[key] += data_2[key]
        else:
            data_1[key] = data_2[key]
    return data_1


def task_2():
    return {key: key**2 for key in range(1, 16)}


def task_3(data: Dict[Any, List[str]]):
    result = [""]

    for values in data.values():
        new_result = []
        for prefix in result:
            for v in values:
                new_result.append(prefix + v)
        result = new_result

    return result


def task_4(data: Dict[str, int]):
    return sorted(data, key=data.get, reverse=True)[:3]


def task_5(data: List[Tuple[Any, Any]]) -> Dict[str, List[int]]:
    result = {}

    for key, value in data:
        if key not in result:
            result[key] = []
        result[key].append(value)

    return result


def task_6(data: List[Any]):
    return list(set(data))


# second solution for task 6 with preserving order of elements

# def task_6(data: List[Any]):
#     result = []
#     seen = set()

#     for item in data:
#         if item not in seen:
#             result.append(item)
#             seen.add(item)

#     return result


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
    if needle == "":
        return 0

    return haystack.find(needle)
