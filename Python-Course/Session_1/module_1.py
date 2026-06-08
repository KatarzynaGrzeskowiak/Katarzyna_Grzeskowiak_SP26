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
    smallest = array[0]

    for num in array:
        if num < smallest:
            smallest = num

    return smallest
