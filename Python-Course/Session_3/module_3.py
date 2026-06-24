# import time
import time
from typing import List

Matrix = List[List[int]]


def task_1(exp: int):
    def power(n: int) -> int:
        return n**exp

    return power


def task_2(*args, **kwags):
    for arg in args:
        print(arg)

    for value in kwags.values():
        print(value)


def helper(func):
    def wrapper(name: str):
        print("Hi, friend! What's your name?")
        result = func(name)
        print("See you soon!")
        return result

    return wrapper


@helper
def task_3(name: str):
    print(f"Hello! My name is {name}.")


def timer(func):
    def wrapper():
        start_time = time.time()
        result = func()
        end_time = time.time()
        run_time = end_time - start_time
        print(f"Finished {func.__name__} in {run_time:.4f} secs")
        return result

    return wrapper


@timer
def task_4():
    return len([1 for _ in range(0, 10**8)])


def task_5(matrix: Matrix) -> Matrix:
    result = []
    for col in range(len(matrix[0])):
        new_row = []
        for row in matrix:
            new_row.append(row[col])
        result.append(new_row)
    return result


def task_6(queue: str):
    stack = []

    pairs = {")": "(", "]": "[", "}": "{"}

    for char in queue:
        if char in "([{":
            stack.append(char)
        elif char in ")]}":
            if not stack or stack[-1] != pairs[char]:
                return False
            stack.pop()

    return len(stack) == 0
