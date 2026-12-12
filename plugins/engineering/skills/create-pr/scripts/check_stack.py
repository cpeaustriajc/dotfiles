"""Compare a planned linear stack with a normalized host response on stdin."""
import json
import sys


def check(plan, observed):
    if len(plan) < 3 or len(set(plan)) != len(plan) or not all(plan):
        raise ValueError("expected a trunk and at least two distinct branch names")
    if not isinstance(observed, dict) or not isinstance(observed.get("bases"), dict):
        raise ValueError("missing host bases")
    if "members" not in observed:
        raise ValueError("unknown membership support")
    members = observed["members"]
    if members is not None and not isinstance(members, list):
        raise ValueError("members must be an ordered list or null")
    for base, head in zip(plan, plan[1:]):
        if head not in observed["bases"]:
            raise ValueError(f"missing base for {head}")
        if observed["bases"][head] != base:
            return f"{head} must target {base}"
    if members is not None and members != plan[1:]:
        return f"expected members {plan[1:]}, got {members}"


if __name__ == "__main__":
    try:
        data = json.load(sys.stdin)
        mismatch = check(sys.argv[1:], data)
    except ValueError as error:
        print(f"blocked: {error}", file=sys.stderr)
        sys.exit(2)
    if mismatch:
        sys.exit(mismatch)
    print("bases verified" if data["members"] is None else "bases and membership verified")
