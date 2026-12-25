"""NACA sections for the c208 scripts (numpy only)."""
import numpy as np


def thickness(x, tc):
    """Half thickness y/c of a NACA four- or five-digit section, closed at the trailing edge."""
    x = np.asarray(x, float)
    return 5 * tc * (0.2969 * np.sqrt(x) - 0.126 * x - 0.3516 * x ** 2 + 0.2843 * x ** 3 - 0.1036 * x ** 4)


def camber230(x):
    """Mean line of the 230xx series (highest near 15 % chord)."""
    x = np.asarray(x, float)
    m, k = 0.2025, 15.957
    return np.where(x < m, k / 6 * (x ** 3 - 3 * m * x ** 2 + m * m * (3 - m) * x), k * m ** 3 / 6 * (1 - x))


def cosine(n, a=0.0, b=1.0):
    """n chord fractions from a to b, closer together at both ends."""
    return a + (b - a) * 0.5 * (1 - np.cos(np.linspace(0, np.pi, n)))


def front(n, b):
    """n chord fractions from 0 to b, close together at the leading edge only."""
    return b * (1 - np.cos(np.linspace(0, np.pi / 2, n)))
