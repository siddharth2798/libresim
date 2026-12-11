#!/usr/bin/env python3
"""Every numbered script in tools/ (NN_name.py / .sh / .md) has its own number (run by hand: python3 tools/test_script_numbers.py).

The number is how people and docs refer to a script ("step 29", "tools/24_..."), and run.sh keys its cache and run order on
the pipeline steps' numbers, so two scripts must never share one. A letter suffix (01b, 01c, 01d) is a different number.
When a new script needs a number, take the next free one (`ls tools | grep '^[0-9]'`). Standard library only.
"""
import os
import re
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
NUMBERED = re.compile(r"^(\d+[a-z]?)_[A-Za-z0-9_]+\.(py|sh|md)$")


class ScriptNumbers(unittest.TestCase):
    def test_no_two_scripts_share_a_number(self):
        by_number = {}
        for name in sorted(os.listdir(HERE)):
            m = NUMBERED.match(name)
            if m:
                by_number.setdefault(m.group(1), []).append(name)
        clashes = {n: files for n, files in by_number.items() if len(files) > 1}
        self.assertEqual(clashes, {}, "give each script its own number: %s" % clashes)

    def test_the_pattern_sees_the_scripts(self):
        names = [n for n in os.listdir(HERE) if NUMBERED.match(n)]
        self.assertGreater(len(names), 30)  # guards the regex itself: a broken pattern would pass the test above for nothing
        self.assertTrue(NUMBERED.match("29_ils_aip.py"))
        self.assertTrue(NUMBERED.match("01b_fetch_imagery.sh"))
        self.assertFalse(NUMBERED.match("a320_tones.py"))


if __name__ == "__main__":
    unittest.main()
