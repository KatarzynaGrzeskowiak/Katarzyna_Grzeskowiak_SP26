# import time
from typing import List

Matrix = List[List[int]]


def task_1(exp: int):
    pass


def task_2(*args, **kwags):
    pass


def helper(func):
    pass


@helper
def task_3(name: str):
    print(f"Hello! My name is {name}.")


def timer(func):
    pass


@timer
def task_4():
    return len([1 for _ in range(0, 10**8)])


def task_5(matrix: Matrix) -> Matrix:
    pass


def task_6(queue: str):
    balance = 0

    for char in queue:
        if char == "(":
            balance += 1
        elif char == ")":
            balance -= 1

        if balance < 0:
            return False

    return balance == 0
