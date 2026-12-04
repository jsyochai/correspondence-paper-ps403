version 14.0
clear all
set more off, permanently
set emptycells drop, permanently

/********	1. Use MM to EA Concordance 

This contains:
	MAP_name from Murdock Map matched by hand to ATLAS_name from Ethnographic Atlas
*/

	use "1_source_data/source_MM_EA_concordance.dta", clear
	
	
/********	2. Merge with Ethnographic Atlas data 

From Murdock 1967 
*/
	preserve
	use "1_source_data/source_ethnographic_atlas_fixed.dta", clear
	rename v107 ATLAS_name
	replace ATLAS_name = subinstr(ATLAS_name, ".", "", .) 
	replace ATLAS_name = subinstr(ATLAS_name, " ", "", .) 
	replace ATLAS_name = "PL.TONGA" if ATLAS_name == "PLTONGA"
	rename v104 ATLAS_lat
	rename v106 ATLAS_lon
	save "4_temp/merge_EA.dta", replace
	restore

	merge m:1 ATLAS_name using "4_temp/merge_EA.dta" 
	keep if _merge == 3

	drop _merge

*	clean "settlement patterns" variable used to measure mobility
	replace v30 = . if v30 == 0
	rename v30 EA_settlement
	
	
/********	3. Merge with Segmentary Lineage Data data 

From Moscana et al. (2020)
*/

	preserve
	use "1_source_data/source_SL_proxy_data_clean.dta", clear
	replace NAME = subinstr(NAME, ".", "", .) 
	replace NAME = subinstr(NAME, " ", "", .) 
	replace NAME = "PL.TONGA" if NAME == "PLTONGA"
	keep seg_lasso NAME
	rename NAME ATLAS_name
	save "4_temp/merge_SL.dta", replace
	restore

	merge m:1 ATLAS_name using "4_temp/merge_SL.dta"
	drop if _merge == 2
	drop _merge
	rename seg_lasso SL

	
/********	4. Merge with World Religion Database data 

From Johnson and Grim (2021)
*/

	merge m:1 ATLAS_name using "1_source_data/source_religion.dta"
	drop if _merge == 2
	drop _merge
	replace  Christian =  Christian/100
	replace Muslim = Muslim / 100

*********
	erase "4_temp/merge_EA.dta"
	erase "4_temp/merge_SL.dta"
	
	save "3_processed_data/processed_ethnicity.dta", replace

