"""Restart-safe, bounded paid-call reservations. No request content is stored."""
from __future__ import annotations
import argparse
import os
import sqlite3
from pathlib import Path

class BudgetError(RuntimeError):
    pass

class Budget:
    def __init__(self, path: str):
        self.path = Path(path).absolute()

    @classmethod
    def initialize(cls, path: str, cap: int) -> 'Budget':
        if not 1 <= cap <= 100000:
            raise ValueError('invalid cap')
        obj = cls(path)
        fd = os.open(obj.path, os.O_CREAT | os.O_EXCL | os.O_WRONLY, 0o600)
        os.close(fd)
        try:
            with sqlite3.connect(obj.path) as db:
                db.execute('CREATE TABLE budget (id INTEGER PRIMARY KEY CHECK(id=1), cap INTEGER NOT NULL CHECK(cap>0), spent INTEGER NOT NULL CHECK(spent>=0 AND spent<=cap))')
                db.execute('INSERT INTO budget VALUES(1, ?, 0)', (cap,))
        except sqlite3.Error:
            # Do not repair, reset or replace a damaged ledger automatically.
            raise BudgetError('budget_initialization_failed') from None
        return obj

    def reserve(self) -> None:
        # Opening with mode=rw forbids automatic database creation after loss.
        if not self.path.is_file() or self.path.is_symlink():
            raise BudgetError('budget_unavailable')
        try:
            with sqlite3.connect(self.path.as_uri() + '?mode=rw', uri=True, timeout=5) as db:
                db.execute('PRAGMA synchronous=FULL')
                db.execute('BEGIN IMMEDIATE')
                row = db.execute('SELECT cap, spent FROM budget WHERE id=1').fetchone()
                if row is None or not all(type(x) is int for x in row) or not 0 <= row[1] < row[0] <= 100000:
                    raise BudgetError('budget_exhausted_or_invalid')
                result = db.execute('UPDATE budget SET spent=spent+1 WHERE id=1 AND spent<cap')
                if result.rowcount != 1:
                    raise BudgetError('budget_unavailable')
        except sqlite3.Error:
            raise BudgetError('budget_unavailable') from None

if __name__ == '__main__':
    parser = argparse.ArgumentParser(description='Initialize a new paid-call ledger, once. Never overwrites an existing one.')
    parser.add_argument('path')
    parser.add_argument('--cap', type=int, required=True)
    args = parser.parse_args()
    Budget.initialize(args.path, args.cap)
