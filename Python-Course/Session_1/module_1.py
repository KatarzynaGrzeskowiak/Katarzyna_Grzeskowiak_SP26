from typing import List


def task_1(array: List[int], target: int) -> List[int]:
    """
    Write your code below
    """
    pass


def task_2(number: int) -> int:
    """
    Write your code below
    """
    pass


def task_3(array: List[int]) -> int:
    """
    Write your code below
    """
    pass


def task_4(string: str) -> int:
    """
    Write your code below
    """
    values = {"I": 1, "V": 5, "X": 10, "L": 50, "C": 100, "D": 500, "M": 1000}

    result = 0
    n = len(string)

    for i in range(n):
        if i < n - 1 and values[string[i]] < values[string[i + 1]]:
            result -= values[string[i]]
        else:
            result += values[string[i]]

    return result


def task_5(array: List[int]) -> int:
    """
    Write your code below
    """
    pass
