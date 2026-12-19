ERLC ?= erlc
ERL_FLAGS ?=
SOURCES := $(wildcard src/*.erl)
BEAMS := $(patsubst src/%.erl,ebin/%.beam,$(SOURCES))

.PHONY: all test test-distributed benchmark clean
all: $(BEAMS)

ebin/%.beam: src/%.erl
	mkdir -p ebin
	$(ERLC) $(ERL_FLAGS) -Werror -o ebin $<

test: all
	python3 tests/test_miner.py

test-distributed: all
	python3 tests/test_distributed.py

benchmark: all
	python3 tests/benchmark.py

clean:
	rm -rf ebin
