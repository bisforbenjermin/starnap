# `make` builds the synthetic bundle, the only one cleared for use. Output: Data/generated/.
OUT := ../../Data/generated
FIXTURES := ../../Tests/CatalogFixtures
.PHONY: synthetic fixtures check hipparcos-evaluation

synthetic:
	python3 build_catalog.py synthetic --out $(OUT)/synthetic

# Regenerate the committed test fixture after a format change.
fixtures:
	python3 build_catalog.py synthetic --out $(FIXTURES) --queries $(FIXTURES)/queries.json

check:
	python3 test_build_catalog.py

# Local evaluation only: CC BY-NC input, not cleared for release. See docs/DATA_SOURCES.md.
hipparcos-evaluation:
	python3 build_catalog.py hipparcos --out $(OUT)/hipparcos --accept-noncommercial
