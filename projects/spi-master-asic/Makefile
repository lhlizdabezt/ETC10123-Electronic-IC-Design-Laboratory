SHELL := /bin/bash

.PHONY: help libs check rtl syn formal-syn post-syn post-syn-sdf pnr placement formal-pnr post-pnr results clean package

help:
	@echo "SPI ASIC project targets:"
	@echo "  make libs          Link campus SAED32 libraries"
	@echo "  make check         Run static project checks"
	@echo "  make rtl           Run RTL simulation"
	@echo "  make syn           Run Design Compiler synthesis"
	@echo "  make formal-syn    Verify RTL vs mapped netlist"
	@echo "  make post-syn      Run zero-delay post-synthesis simulation"
	@echo "  make post-syn-sdf  Run SDF-annotated post-synthesis simulation"
	@echo "  make pnr           Run ICC2 physical design"
	@echo "  make placement     Resume only the ICC2 placement stage"
	@echo "  make formal-pnr    Verify mapped netlist vs PnR netlist"
	@echo "  make post-pnr      Run SDF-annotated post-PnR simulation"
	@echo "  make results       Extract a compact result summary"
	@echo "  make package       Create a source-only submission ZIP"

libs:
	bash Lib/setup_campus_libraries.sh

check:
	bash scripts/quality_check.sh

rtl:
	bash Sim/RTL/run_rtl.sh

syn:
	bash syn/run_synthesis.sh

formal-syn:
	bash Formal/Post_syn/run_formal.sh

post-syn:
	bash Sim/Post_Syn/run_post_syn.sh

post-syn-sdf:
	bash Sim/Post_Syn/run_post_syn_sdf.sh

pnr:
	bash PnR/run_pnr.sh

placement:
	bash PnR/run_placement.sh

formal-pnr:
	bash Formal/Post_PnR/run_formal.sh

post-pnr:
	bash Sim/Post_PnR/run_post_pnr.sh

results:
	bash scripts/collect_results.sh

clean:
	bash scripts/clean_generated.sh

package:
	bash scripts/package_submission.sh
