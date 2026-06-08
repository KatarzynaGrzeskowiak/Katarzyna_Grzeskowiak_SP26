from typing import List


def task_1(array: List[int], target: int) -> List[int]:
    """
    Write your code below
    """
    seen = set()

    for num in array:
        needed = target - num

        if needed in seen:
            return [needed, num]

        seen.add(num)
    return []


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
    pass


def task_5(array: List[int]) -> int:
    """
    Write your code below
    """
    pass
