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
    sign = -1 if number < 0 else 1
    number = abs(number)

    result = 0

    while number > 0:
        digit = number % 10
        result = result * 10 + digit
        number = number // 10

    return result * sign


def task_3(array: List[int]) -> int:
    """
    Write your code below
    """
    n = len(array)

    for i in range(n):
        for j in range(i):
            if array[i] == array[j]:
                return array[i]

    return -1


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
