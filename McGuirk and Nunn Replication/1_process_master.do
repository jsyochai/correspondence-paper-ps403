
/*	1_process_master.do
		
		Input files:		1_source_data/
		Processing files:	2_process_code/
		Output files:		3_processed_data/
		
	This do-file generates the analysis dataset: 3_processed_data/processed_source.dta
*/

***************************************************
*		Prologue
***************************************************
clear

*	Set path
	*global	folder "[/INSERT FILEPATH/]" 

*	Set directory 
cd "$folder/1_process/"

*	Set Stata version
version 17

*	Install additional packages if necessary
net install reghdfe, 		from("$folder/reghdfe-5.9.0") replace
ssc install ftools, 		replace
ssc install acreg, 			replace
ssc install balancetable, 	replace
ssc install estout, 		replace
ssc install ereplace,		replace
ssc install hdfe, 			replace
net install dm0080, 		from("http://www.stata-journal.com/software/sj15-2") replace
ssc install shp2dta,		replace

*	Set up 
set more off
set seed 12345
cap log close
log using "log_source.txt", text replace


clear all
set more off, permanently
set maxvar 15000
set emptycells drop, permanently
set seed 12345


********************************************************************************
*	A.	BUILD DATASET
********************************************************************************


/********	1. Use Grid

This contains:
	x and y coordinates for 0.5 cells covering Africa
	Murdock map group name
	Cell ID
	Murdock map group names for contiguous neighbours of cell's Murdock map group, ordered by distance from cell centroid
	Distance to each of these contiguous neighbours from cell centroid, in order
	
	Grid is from McGuirk and Burke (2020); shapefile is murdock_shapefile from Nunn and Wantchekon (2011)
	Distances calculated using Albers projection
*/
	use "1_source_data/source_grid_map.dta", clear


/********	2. Merge in processed ethnicity data

	Using data processed in process_ethnicity_data.do
	Code aligns variables values to prepare for merge:
*/
	preserve
		clear
		do "2_process_code/process_ethnicity_data.do"
	restore

	rename NAME MAP_name
	replace MAP_name = subinstr(MAP_name, ".", "", .) 
	replace MAP_name = subinstr(MAP_name, " ", "", .) 
	replace MAP_name = "ARUSHA" if MAP_name == "ALAGYA" 

	forvalues i = 1/1 {
	sort nbr_name`i'
	replace nbr_name`i' = subinstr(nbr_name`i', ".", "", .) 
	replace nbr_name`i' = subinstr(nbr_name`i', " ", "", .)
	replace nbr_name`i' = "ARUSHA" if nbr_name`i' == "ALAGYA"
	}

	merge m:1 MAP_name using "3_processed_data/processed_ethnicity.dta" 
	
	gen MAP_ATLAS_match = _merge == 3
	gen MAP_missing = _merge == 2  // 54 groups too small to be assigned cells
	drop _merge

*	Assign ethnicity data to neighbors
	preserve 
		forvalues i = 1/1 {
		use "3_processed_data/processed_ethnicity.dta", clear
		keep MAP_name EA_settlement v4 v40 v5 v28 v32 v33 v34 SL Muslim* Christian*
		rename MAP_name nbr_name`i'
		rename EA_settlement nbr`i'_settle
		rename v4 nbr`i'_v4
		rename v40 nbr`i'_v40
		rename v5 nbr`i'_v5
		rename v28 nbr`i'_v28
		rename v32 nbr`i'_v32
		rename v33 nbr`i'_v33
		rename v34 nbr`i'_v34
		rename SL nbr`i'_SL
		rename Muslim nbr`i'_Muslim
		rename MuslimPop nbr`i'_MuslimPop
		rename Christian nbr`i'_Christian
		rename ChristianPop nbr`i'_ChristianPop
		sort nbr_name`i'
		save "4_temp/nbr`i'.dta", replace
		}
	restore

	forvalues i = 1/1 {
	sort nbr_name`i'
	merge m:1 nbr_name`i' using "4_temp/nbr`i'.dta"
	drop if _merge == 2
	drop _merge
	}

	forvalues i = 1/1 {
	erase "4_temp/nbr`i'.dta"
	}

		
/********	3. Convert to panel dataset

	From 1985 to 2020
*/
	gen year = 1985
	save "4_temp/years.dta"

	preserve
		foreach i of num 1986/2020 {
		use "4_temp/years.dta", clear
		replace year = `i'
		save "4_temp/year`i'.dta"
		}
	restore

	foreach i of num 1986/2020 {
	append using "4_temp/year`i'.dta"
	}

	foreach i of num 1986/2020 {
	erase "4_temp/year`i'.dta"
	}
	erase "4_temp/years.dta"


/********	4. Save 54 groups not assigned to cells

	Append later as neighbours where appropriate
*/
	preserve 
		keep if MAP_missing == 1
		save "4_temp/MAP_missing.dta", replace
	restore
	drop if MAP_missing == 1

	
/********	5. Merge in UCDP data

	Using data processed in process_ucdp_data.do
*/
	preserve
		clear
		do "2_process_code/process_ucdp_data.do"
	restore

	merge 1:1 gid year using "3_processed_data/processed_ucdp.dta"
	drop if _merge ==2
	drop _merge

	*Assign zeros to UCDP variables where applicable (because the using data is event-based ==> no zeros)
	foreach var of varlist  ucdp* incid_jihad_ucdp incid_nonjihad_ucdp {
	replace `var' = 0 if `var' == . & inrange(year,1989,2018)
	}

		
*********	6. Merge in PRIO data

	merge 1:1 gid year using "1_source_data/source_prio2.dta"
	drop if _merge ==2
	drop _merge


/********	7. Merge in ACLED data

	Using data processed in process_acled_data.do
*/
	preserve
		clear
		do "2_process_code/process_acled_data.do"
	restore

	merge 1:1 cell  year using "3_processed_data/processed_acled.dta"
	drop if _merge ==2
	drop _merge
		
	foreach var of varlist  acled*  {
	replace `var' = 0 if `var' == . & inrange(year,1997,2020)
	}


*********	8. Merge in Beck Sieber data
	
	merge m:1 cell using "1_source_data/source_bs.dta"
	keep if _merge == 3
	drop _merge

	
*********	9. Merge in Ethnic Power Relations (EPR) data


	preserve
		clear
		do "2_process_code/process_EPR_data.do"
	restore

	merge m:1 MAP_name country year using "3_processed_data/processed_EPR.dta"
	drop if _merge ==2
	drop _merge


/********	10. Merge in AidData data

*/	
	preserve
		clear
		do "2_process_code/process_aiddata_data.do"
	restore

	merge m:1 country year using "3_processed_data/processed_aiddata.dta"
	drop if _merge ==2
	drop _merge	
	
	foreach var in AD_CORE_TAG AD_CORE_TNG  AD_CORE_OAG AD_CORE_ONG AD_CORE_IR ///
		AD_CORE_FR AD_CORE_CR AD_CORE_FC AD_CORE_LD  {
			bysort cell (year) : gen `var'_cl = sum(`var'_num)
			drop `var'_num 
			}
			
* 	divide by cells and take lags		
	bys country year : gen cy_cells = _N
	sort cell year
	foreach var of varlist AD_CORE*cl {
	replace `var' = `var' / cy_cells
	gen l`var' = l.`var'
	drop `var'
	rename l`var' `var'
	replace `var' = . if year>2014
	}

	label var AD_CORE_TAG "Total Agriculture Aid"
	label var AD_CORE_TNG "Total Non-Agriculture Aid"
	label var AD_CORE_IR "Irrigation Projects"
	label var AD_CORE_FR "Forestry Projects"
	label var AD_CORE_CR "Conservation Projects"
	label var AD_CORE_LD "Land Projects"
	label var AD_CORE_OAG "Other Agriculture Projects"
	label var AD_CORE_ONG "Other Non-Agriculture Projects"
			
/********	11. Merge in Koppen Geiger climate zone data
	
	If needed:
		ssc install shp2dta
		net install dm0080.pkg, replace // note: may be necessary to enter "type dm0080" and install manually
*/	
	preserve
		clear
		do "2_process_code/process_KG_data.do"
		cd "$folder/1_process/"
		erase "1_source_data/source_Koppen_Geiger_climate_zones/1976-2000_GIS/1976-2000_coordinates.dta"
		erase "1_source_data/source_Koppen_Geiger_climate_zones/1976-2000_GIS/1976-2000_data.dta"
	restore
	
	merge m:1 x y cell using "3_processed_data/processed_KG.dta"
	keep if _merge == 3
	drop _merge

	
********	12. Merge in WB Pink Sheet commodity price data

	merge m:1 year using   "1_source_data/source_commodity_prices.dta"
	drop if _merge == 2
	drop _merge	

	
/********	13. Merge in seasonal data for rain, phytomass, UCDP conflict

	Annual and seasonal data on rain 
	Annual and seasonal data on phytomass 
	Seasonal data on UCDP conflict (incidence per month and number per month) 

*/	
	preserve
		do "2_process_code/process_seasonal_data.do"
	restore
	
	merge 1:1 x y year using   "3_processed_data/processed_seasonal.dta"
	drop if _merge == 2
	drop _merge	
	
	
*********	14. Merge in conservation data
	
	merge m:1 country MAP_name year using  "1_source_data/source_conservation.dta"
	drop if _merge == 2
	drop _merge


********************************************************************************
*	B.	PROCESS VARIABLES
********************************************************************************


*********	1. Predicted Phytomass Index

	reghdfe phytomass prec_gpcc, noa
	predict pred_phyt_rain

	reghdfe phytomass prec_gpcc c.prec_gpcc#c.prec_gpcc, noa
	predict pred_phyt_r2

	reghdfe phytomass temp, noa
	predict pred_phyt_temp

	reghdfe phytomass temp c.temp#c.temp, noa
	predict pred_phyt_t2

	reghdfe phytomass prec_gpcc temp, noa
	predict pred_phyt_raintemp

	reghdfe phytomass prec_gpcc c.prec_gpcc#c.prec_gpcc c.prec_gpcc#c.temp temp c.temp#c.temp , noa
	predict pred_phyt_rain2temp2


********	2. Average Rain
	
	foreach var of varlist prec_gpcc  {
	bys cell: egen c_m_`var' = mean(`var') if inrange(year, 1989,2019)
	}

	
********	3. Assign (non EA) group variables to neighbouring territories

*	a. Save group level variables
	preserve
		keep year MAP_name prec_gpcc phytomass pred_phyt* c_m_* temp  
		foreach i of varlist  prec_gpcc phytomass pred_phyt* c_m_* temp  {
		bys year MAP_name: egen g_`i' = mean(`i')
		}
		bys year MAP_name: keep if _n==1
		keep year MAP_name g_*
		save "4_temp/group_weather.dta", replace
	restore

*	b. Assign to neighbors
	preserve
		forvalues k = 1/1 {
		use "4_temp/group_weather.dta", clear
		rename MAP_name nbr_name`k'
		foreach i of varlist g_* {
		rename `i' nbr`k'_`i'
		}
		sort nbr_name`k'
		save "4_temp/nbr`k'.dta", replace
		}
	restore

	forvalues i = 1/1 {
	sort nbr_name`i'
	merge m:1 year nbr_name`i' using "4_temp/nbr`i'.dta"
	drop if _merge == 2
	drop _merge
	erase "4_temp/nbr`i'.dta"
	}
	erase "4_temp/group_weather.dta"

*	c. Own group
	foreach i of varlist prec_gpcc phytomass pred_phyt* c_m_* temp   {
	bys year MAP_name: egen g_`i' = mean(`i')
}


/********	4. Assigning neighbor weather variables to cells that have "missing" MAP neighbors

	Missing MAP groups are groups that are too small to be assigned their own cell 
	They fall between cell centroids, but they are still eligible neighbours 
	So we assign them as neighbors using the original EA variables plus the weather data pertaining to the nearest cell 
*/

*	a. Create cell level weather variables 
	preserve
		keep cell year prec_gpcc phytomass pred_phyt* c_m_* temp  
		save "4_temp/MM_temp.dta", replace
	restore 

*	b. Missing Map groups. Identify nearest cell to each group.  
	preserve 
		use "4_temp/MAP_missing.dta", clear 
		geonear MAP_name MAP_lat MAP_lon using "1_source_data/source_grid_map.dta", neighbors(cell y x)
		drop if km_to > 75
		gen nbr1_MAP_missing = 1
		keep MAP_name nid year nbr1_MAP_missing 
		rename MAP_name nbr_name1
		rename nid cell

		merge m:1 cell year using "4_temp/MM_temp.dta" // merge cell level variable to Missing MAP group
		keep if _merge == 3
		tab  nbr1_MAP_missing
		foreach j of varlist prec_gpcc phytomass pred_phyt* c_m_* temp  {
		 rename `j' nbr1_g_`j' 
		}

		drop _merge cell
		bys nbr_name1 year : keep if _n == 1
		save "4_temp/nbr1_cell", replace
	restore

	forvalues i = 1/1 {
	sort nbr_name`i'
	merge m:1 year nbr_name`i' using "4_temp/nbr`i'_cell.dta", update // merge to neighbor ID
	drop if _merge == 2 
	drop  _merge 
	}

	erase "4_temp/MM_temp.dta"
	forvalues i = 1/1 {
	erase "4_temp/nbr`i'_cell.dta"
	}


********	5. Misc. prep for analysis 
	
*	a. Grouping variables 
	egen cy = group(country year)
	egen kg_y = group(KG_climate year)
	egen group_gy = group(MAP_name year)
	egen ctry = group(country)
	
*	b. Convert distance to kilometres
	forvalues i = 1/1 {
	replace near_dist`i' = near_dist`i'/1000
	}

*	c. Shorten names (for long interaction var names)
	rename *nbr* *n*
	rename *bs_agr* *bs_ag*
	rename *bs_sah* *bs_sp*
	rename *pred_phyt* *pp*
	rename *rain2temp2* *r2t2*
	rename *g_c_m_prec* *g_cm_prec
	
*	d.	Global macro for weather vars
	global weather prec_gpcc temp phytomass pp_rain pp_r2 pp_temp pp_t2 pp_raintemp pp_r2t2
	

********	6. EA Variables
	
*	a. Binary variables for categories of mobility 
	tab EA_settlement, gen(nomad_)

	gen nomad_12 = nomad_1 ==1 | nomad_2 == 1
	replace nomad_12 = . if missing(EA_settlement)

	gen nomad_1234 = nomad_1 ==1 | nomad_2 == 1 | nomad_3 == 1 | nomad_4 == 1
	replace nomad_1234 = . if missing(EA_settlement)

	forvalues i = 1/1 {
	forvalues j = 1/8 {
	gen n`i'_nomad_`j' = 0 
	replace n`i'_nomad_`j' = 1 if n`i'_settle == `j'
	replace n`i'_nomad_`j' = . if missing(n`i'_settle)
	}
	}

	forvalues i = 1/1 {
	gen n`i'_nomad_12 = 1 if n`i'_nomad_1 ==1 | n`i'_nomad_2 == 1
	replace n`i'_nomad_12 = 0 if n`i'_nomad_12 != 1
	replace n`i'_nomad_12 = . if missing(n`i'_settle)
	}

	forvalues i = 1/1 {
	gen n`i'_nomad_1234 = 1 if n`i'_nomad_1 ==1 | n`i'_nomad_2 == 1| n`i'_nomad_3 == 1 | n`i'_nomad_4 == 1
	replace n`i'_nomad_1234 = 0 if n`i'_nomad_1234 != 1
	replace n`i'_nomad_1234 = . if missing(n`i'_settle)
	}

* 	b. Dependence on animal husbandry (v4) and agriculture (v5)
	forvalues i=4/5{
	gen v`i'_rep=.
	replace v`i'_rep=2.5 if v`i'==0
	replace v`i'_rep=10.5 if v`i'==1
	replace v`i'_rep=20.5 if v`i'==2
	replace v`i'_rep=30.5 if v`i'==3
	replace v`i'_rep=40.5 if v`i'==4
	replace v`i'_rep=50.5 if v`i'==5
	replace v`i'_rep=60.5 if v`i'==6
	replace v`i'_rep=70.5 if v`i'==7
	replace v`i'_rep=80.5 if v`i'==8
	replace v`i'_rep=92 if v`i'==9
	replace v`i'_rep=v`i'_rep/100
	}

	forvalues i=1/1{
	forvalues j=4/5{
	gen n`i'_v`j'_rep=.
	replace n`i'_v`j'_rep=2.5 if n`i'_v`j'==0
	replace n`i'_v`j'_rep=10.5 if n`i'_v`j'==1
	replace n`i'_v`j'_rep=20.5 if n`i'_v`j'==2
	replace n`i'_v`j'_rep=30.5 if n`i'_v`j'==3
	replace n`i'_v`j'_rep=40.5 if n`i'_v`j'==4
	replace n`i'_v`j'_rep=50.5 if n`i'_v`j'==5
	replace n`i'_v`j'_rep=60.5 if n`i'_v`j'==6
	replace n`i'_v`j'_rep=70.5 if n`i'_v`j'==7
	replace n`i'_v`j'_rep=80.5 if n`i'_v`j'==8
	replace n`i'_v`j'_rep=92 if n`i'_v`j'==9
	replace n`i'_v`j'_rep=n`i'_v`j'_rep/100
	}
	}

	rename v4_rep EAp
	forvalues i = 1/1 {
	rename n`i'_v4_rep   n`i'_EAp
	}

	rename v5_rep EA_ag
	forvalues i = 1/1 {
	rename n`i'_v5_rep   n`i'_EA_ag
	}

*	c. Animals (large)
	replace v40 = . if v40 == 0
	forvalues i = 1/1 {
	replace n`i'_v40 = . if n`i'_v40 == 0
	}

	gen herd = 1 if v40 >= 3 & v40 <= 7 & !missing(v40)
	replace herd = 0 if v40 < 3 

	forvalues i = 1/1 {
	gen n`i'_herd = 1 if n`i'_v40 >= 3 & n`i'_v40 <= 7 & !missing(n`i'_v40)
	replace n`i'_herd = 0 if n`i'_v40 < 3
	}


* 	d. Jurisductional hierarchy beyond local community
	gen EA_jh = v33
	replace EA_jh = . if v33 == 0
	replace EA_jh = EA_jh - 1
	
	forvalues i = 1/1 {
	gen n`i'_EA_jh = n`i'_v33
	replace n`i'_EA_jh = . if n`i'_v33 == 0
	replace n`i'_EA_jh = n`i'_EA_jh - 1
	}

* 	e. High gods 
	gen 	EA_v34 = 1 if v34 == 4
	replace EA_v34 = 0 if inrange(v34, 1,3)
	
	forvalues i = 1/1 {
	gen n`i'_EA_v34 = 1 if n`i'_v34 == 4
	replace n`i'_EA_v34 = 0 if inrange(n`i'_v34, 1,3)
	}

	tab v34, gen(EA_gods_)

	forvalues i = 1/1 {
	tab n`i'_v34, gen(n`i'_EA_gods_)
	}


*	Generate interactions
	gen herdXEApXn12 = herd * EAp * nomad_12 
	forvalues i = 1/1 {
	 gen n`i'_herdXEApXn12 = n`i'_herd * n`i'_EAp * n`i'_nomad_12
	}

	gen herdXEApXn1234 = herd * EAp * nomad_1234 
	forvalues i = 1/1 {
	 gen n`i'_herdXEApXn1234 = n`i'_herd * n`i'_EAp * n`i'_nomad_1234
	}

	gen EApXn12 =  EAp * nomad_12 
	forvalues i = 1/1 {
	 gen n`i'_EApXn12 = n`i'_EAp * n`i'_nomad_12
	}

	gen EApXn1234 = EAp * nomad_1234 
	forvalues i = 1/1 {
	 gen n`i'_EApXn1234 = n`i'_EAp * n`i'_nomad_1234
	}

	gen herdXEAp = herd * EAp 
	forvalues i = 1/1 {
	 gen n`i'_herdXEAp = n`i'_herd * n`i'_EAp 
	}

*	AG cells: more than 35% reliance
	cap drop AG
	gen AG = EA_ag > 0.4 & !missing(EA_ag)
	replace AG = . if missing(EA_ag)

	
********	7. Weather shocks X pastoral (etc.) variables

	global pastoral c_m_* EA_gods* Muslim* Christian* SL EA_v34 EAp herd herdXEAp EApXn12 EApXn1234 herdXEApXn* EA_ag EA_jh nomad_12 nomad_1234
	
	global g_pastoral g_cm_* EA_gods* Muslim* Christian* SL EA_v34  EAp herd herdXEAp  EApXn12  EApXn1234 herdXEApXn12 herdXEApXn1234 EA_ag EA_jh nomad_12 nomad_1234 

* 	Own cell: weather X pastoral 
	foreach vari of varlist $weather {
	foreach varj of varlist $pastoral {

	gen `vari'_X_`varj' = `vari' * `varj'
	}
	}

*	Own group: weather X pastoral
	foreach vari of varlist $weather {
	foreach varj of varlist $g_pastoral {

	gen g_`vari'_X_`varj' 	= g_`vari' * `varj'
	}
	}

*	Neighbor group: weather X pastoral 
	forvalues i = 1/1 {
	foreach vari of varlist $weather {
	foreach varj of varlist $g_pastoral {
	 gen n`i'_`vari'_X_`varj' = n`i'_g_`vari' * n`i'_`varj'
	}
	}
	}


*********	8. Conflict variables

* 	UCDP
	rename ucdp_10 ucdp_all_10

* 	Combine two- and one-sided for UCDP state and non-state
	generate 	ucdp_state_10 = 1 if ucdp_t1_state == 1 | ucdp_st3 == 1
	replace 	ucdp_state_10 = 0 if ucdp_t1_state == 0 & ucdp_st3 == 0

	generate 	ucdp_nonstate_10 = 1 if ucdp_t2_nonstate == 1 | ucdp_nst3 == 1
	replace 	ucdp_nonstate_10 = 0 if ucdp_t2_nonstate == 0 & ucdp_nst3 == 0
	
* 	ACLED
	rename 	acled_t1t6 				acled_all_10 
	rename 	acled_t1t6_state 		acled_state_10 
	rename 	acled_t1t6_non_state 	acled_nonstate_10 

*	Generate tags
	xtset cell year 

	sort cell year 
	bys cell: 			gen 	tag_c = _n == 1

	sort cell year 
	bys cell year: 		gen 	tag_cy = _n == 1

	sort MAP_name cell year 
	bys MAP_name: 		gen 	tag_g = _n == 1

	sort MAP_name cell year 
	bys MAP_name year: 	gen 	tag_gy = _n == 1

	sort country MAP_name cell year 
	bys country MAP_name year: 	gen 	tag_cgy = _n == 1

	sort  year cell
	bys  year: 			gen 	tag_y = _n == 1

	sort country cell year 
	bys  country  year: 		gen 	tag_ctry_y = _n == 1


********	9. THP political power
	
	preserve
		foreach var of varlist  EPR_mcy  EPR_my   {
			replace `var' = `var' / 5 
		}
		replace EPR_mcy = . if missing(herdXEApXn1234)
		
	*	Country level continuous pastoral power: cy_np_power
	*	This is the sum of THP x EPR over all map groups per country-year, divided by the sum of all EPR over all map groups per country year: 0-1
	
		bys country MAP_name year: gen cmy1 = _n == 1 
		
		gen cy_np_power = herdXEApXn1234 *  EPR_mcy if cmy1 == 1						
		gen cy_total_power =   EPR_mcy if cmy1 == 1 	
		
		bys country year: egen cy_np_power1 = total(cy_np_power), missing				
		bys country year: egen cy_total_power1 = total(cy_total_power), missing		
		
		replace cy_np_power = cy_np_power1												
		drop cy_np_power1
		replace cy_total_power = cy_total_power1										
		drop cy_total_power1
		replace cy_np_power = cy_np_power/cy_total_power 	
		
		label var cy_np_power "THP Power Share"
		xtset cell year 
		gen lcy_np_power = l.cy_np_power
		label var lcy_np_power "THP Power Share"
		
		keep x y cell year country lcy_np_power  cy_np_power EPR_my
		save "4_temp/processed_EPR_variable.dta", replace
	restore

	merge m:1 cell country year using "4_temp/processed_EPR_variable.dta"
	drop if _merge == 2
	drop _merge 

	bys MAP_name year: egen my_EPR_my = mean(EPR_my)
	
	
********	10. Population
	
	gen pop1990 = pop_gpw_sum if year == 1990 
	bys cell: egen mpop1990 = mean(pop1990)
	replace pop1990 = mpop1990
	drop mpop1990
	gen ln_pop1990 = ln(pop1990)
	label var ln_pop1990 "ln(Population) [$\gamma_{3}$]"
	
	
********	11. Estimation sample for phytomass regressions

	areg   phytomass temp prec_gpcc i.cy, a(cell)
	gen ES =  e(sample) == 1


********	12. Misc.

*	Indicator for seasonal
	gen grow_duration = growend - growstart + 1 if growend >= growstart
	replace grow_duration = 12 - growstart + growend + 1 if growstart > growend
	gen seasonal = grow_duration != 12
	replace seasonal = . if grow_duration == .
	bys cell : ereplace seasonal = mean(seasonal)

*	Shorten variabl enames
	rename *nomad_12* 	*n12*

*	Time-varying covariates	
	foreach x2 of varlist n1_herdXEApXn12 herdXEApXn12 n1_herdXEApXn1234 herdXEApXn1234 {
	cap gen  year_X_`x2' = year * `x2'
	cap gen  p_energy_X_`x2' = p_energy * `x2'
	cap gen  p_metmin_X_`x2' = p_metalmineral * `x2'
	cap gen  p_precmet_X_`x2' = p_precious_metals * `x2'
	cap gen  p_agri_X_`x2' = p_agriculture * `x2'
	}
	
*	High gods covariate  
	gen EA_highgods = 1 if  EA_gods_4 ==1 | EA_gods_5 ==1 
	replace EA_highgods = 0 if  EA_gods_2 ==1 | EA_gods_3 ==1 
	
*	Balance table treatment indicator
	gen treat = 1 if herdXEApXn1234 > 0 & !missing(herdXEApXn1234)
	replace treat = 0 if herdXEApXn1234 == 0

*	Rain X average rain (0-1) covariate
	summ n1_g_cm_prec, det
	gen n1_prec_gpcc_X_g_cm_prec01 = n1_prec_gpcc_X_g_cm_prec / r(max)
	label var n1_prec_gpcc_X_g_cm_prec01  "\hspace{15pt}  	Rain $\times$ Average Rain (0-1)"

*	Rename vars to match analysis file 
	rename gs_ucdp_10 gs_ucdp_all_10
	rename ds_ucdp_10 ds_ucdp_all_10
	
	
********************************************************************************
*	C.	TRIM DATASET AND ASSIGN LABELS
********************************************************************************


keep ///
	tag_g* tag_c* x y cell year kg_y cy ES country KG_climate group_gy MAP_name	treat ctry		///
	ucdp_all_10 ucdp_state_10 ucdp_nonstate_10 acled_all_10 acled_state_10 acled_nonstate_10 	///
	n1_herdXEApXn12 n1_herdXEApXn1234 herdXEApXn12 herdXEApXn1234 								///
	prec_gpcc  prec_gpcc_X_n12 prec_gpcc_X_herdXEAp prec_gpcc_X_herdXEApXn12					///
	g_prec_gpcc g_prec_gpcc_X_n12 g_prec_gpcc_X_herdXEAp g_prec_gpcc_X_herdXEApXn12				///
	n1_g_prec_gpcc n1_prec_gpcc_X_n12 n1_prec_gpcc_X_herdXEAp n1_prec_gpcc_X_herdXEApXn12		///
	prec_gpcc_X_herdXEApXn1234 g_prec_gpcc_X_herdXEApXn1234 n1_prec_gpcc_X_herdXEApXn1234		///	
	EA_ag AG bs_np bs_ag ln_pop1990																///
	temp g_temp n1_g_temp temp_X_herdXEApXn12 g_temp_X_herdXEApXn12 n1_temp_X_herdXEApXn12 		///
	phytomass g_phytomass n1_g_phytomass 														///
	phytomass_X_herdXEApXn12 g_phytomass_X_herdXEApXn12 n1_phytomass_X_herdXEApXn12 			///
	gs_* ds_* seasonal incid_jihad_ucdp incid_nonjihad_ucdp 									///
	Muslim n1_prec_gpcc_X_Muslim g_prec_gpcc_X_Muslim prec_gpcc_X_Muslim  						///
	Christian n1_prec_gpcc_X_Christian g_prec_gpcc_X_Christian prec_gpcc_X_Christian 			///
	my_EPR_my cy_np_power lcy_np_power 															///
	AD_CORE_TAG AD_CORE_TNG AD_CORE_IR AD_CORE_FR AD_CORE_CR AD_CORE_LD AD_CORE_OAG AD_CORE_ONG ///
 	year_X_herdXEApXn12 year_X_n1_herdXEApXn12 													///
	p_energy_X_herdXEApXn12	p_energy_X_n1_herdXEApXn12 											///
	p_metmin_X_herdXEApXn12 p_metmin_X_n1_herdXEApXn12 											///
	p_precmet_X_herdXEApXn12 p_precmet_X_n1_herdXEApXn12 										///
	p_agri_X_herdXEApXn12 p_agri_X_n1_herdXEApXn12 												///
	EA_jh n1_prec_gpcc_X_EA_jh g_prec_gpcc_X_EA_jh prec_gpcc_X_EA_jh 							///
	SL n1_prec_gpcc_X_SL g_prec_gpcc_X_SL prec_gpcc_X_SL             							///
	EA_highgods n1_prec_gpcc_X_EA_gods_4 g_prec_gpcc_X_EA_gods_4 prec_gpcc_X_EA_gods_4 			///
	n1_prec_gpcc_X_EA_gods_5 g_prec_gpcc_X_EA_gods_5 prec_gpcc_X_EA_gods_5 						///
	gcy_share_ac cy_share_ac rocy_share_ac 														///
	nlights_calib_mean ucdp_num 																///
	g_prec_gpcc_X_g_cm_prec	prec_gpcc_X_c_m_prec_gpcc n1_prec_gpcc_X_g_cm_prec01 				///
	pp_rain pp_rain_X_herdXEApXn12 g_pp_rain g_pp_rain_X_herdXEApXn12    						///
	n1_pp_rain_X_herdXEApXn12 n1_g_pp_rain  													///
	n1_pp_r2_X_herdXEApXn12 n1_g_pp_r2 g_pp_r2_X_herdXEApXn12 g_pp_r2 pp_r2_X_herdXEApXn12 pp_r2   
	
	
********	LABELS FOR DESCRIPTIVE STATS

*Cell-Year
label var ucdp_all_10 "UCDP: I(Any Conflict), 0/1"
label var ucdp_state_10 "UCDP: I(State Conflict), 0/1"
label var ucdp_nonstate_10 "UCDP: I(Nonstate Conflict), 0/1"
label var acled_all_10 "ACLED: I(Any Conflict), 0/1"
label var acled_state_10 "ACLED: I(State Conflict), 0/1"
label var acled_nonstate_10 "ACLED: I(Nonstate Conflict), 0/1"
label var prec_gpcc "Precipitation, cm/month"
label var phytomass "Phytomass, kg/ha/day"
label var temp "Temperature, $^{\circ}C$"
label var n1_g_prec_gpcc "Nearest Neighbor Precipitation, cm/month"
label var n1_g_phytomass "Nearest Neighbor Phytomass, kg/ha/day"
label var n1_g_temp "Nearest Neighbor Temperature, $^{\circ}C$"
label var nlights_calib_mean "Nighttime Lights, 0-1"

*Cell
label var n1_herdXEApXn12 "Nearest Neighbor Transhumant Pastoralism (Narrow Definition), 0-1"
label var n1_herdXEApXn1234 "Nearest Neighbor Transhumant Pastoralism (Broad Definition), 0-1"
label var bs_np "B-S: Land Suitability for Transhumant Pastoralism, 0-1"
label var bs_ag "B-S: Land Suitability for Agriculture, 0-1"
label var ln_pop1990 "ln(Population) in 1990"

*Ethnic-Group-Year Level
label var g_prec_gpcc "Precipitation, cm/month"
label var g_phytomass "Phytomass, kg/ha/day"
label var g_temp "Temperature, $^{\circ}C$"
label var my_EPR_my "EPR: Political Power, 0-5"

*Ethnic Group Level
label var herdXEApXn12 "Transhumant Pastoralism (Narrow Definition), 0-1"
label var herdXEApXn1234 "Transhumant Pastoralism (Broad Definition), 0-1"
label var EA_ag "EA: Agriculture, 0-1"
label var EA_jh "EA: Jurisdictional Hierarchy, 0-4"
label var EA_highgods "EA: Belief in High Gods, 0/1"
label var Muslim "Share Muslim, 0-1"
label var Christian "Share Christian, 0-1"
label var SL "Segmentary Lineage, 0-1"

*** OTHER LABELS
label var AG "Agricultural Cell"
label var year "Year"
label var country "Country"
label var ucdp_num "Number of UCDP Events"
label var tag_c "Cell Level Tag"
label var tag_g "Ethnicity Level Tag"
label var tag_gy "Ethnicity-Year Level Tag"
label var tag_cgy "Country-Ethnicity-Year Level Tag"
label var tag_ctry_y "Country-Year Level Tag"
label var ES "Sample for Phytomass Regression"
label var treat "Indicator for THP Sample"
label var seasonal "Seasonal Cells"
label var prec_gpcc_X_c_m_prec_gpcc  "\hspace{15pt} Rain $\times$ Average Rain"
label var g_prec_gpcc_X_g_cm_prec  "\hspace{15pt} Rain $\times$ Average Rain"
label var KG_climate  "Climate Zone"
label var MAP_name  "Ethnic Territory"

label var   gs_ucdp_all_10 		"\shortstack{ \\ UCDP Incidence \\ Year Equiv.}"
label var   gs_ucdp_num 		"\shortstack{ \\ UCDP Number \\ Year Equiv.}"
label var   ds_ucdp_all_10 		"\shortstack{ \\ UCDP Incidence \\ Year Equiv.}"
label var   ds_ucdp_num 		"\shortstack{ \\ UCDP Number \\ Year Equiv.}"

foreach v in pp_rain  {
label var n1_`v'_X_herdXEApXn12 		"\hspace{15pt} Phytomass Index [$ f(rain)$] $\times$ Transhumant Pastoral"	
label var n1_g_`v' 						"\hspace{15pt} Phytomass Index [$ f(rain)$]"	
label var g_`v'_X_herdXEApXn12 			"\hspace{15pt} Phytomass Index [$ f(rain)$] $\times$ Transhumant Pastoral"		
label var g_`v'							"\hspace{15pt} Phytomass Index [$ f(rain)$]"	
label var `v'_X_herdXEApXn12 			"\hspace{15pt} Phytomass Index [$ f(rain)$]   $\times$ Transhumant Pastoral"		
label var `v' 							"\hspace{15pt} Phytomass Index [$ f(rain)$]"	
}

foreach v in pp_r2  {
label var n1_`v'_X_herdXEApXn12 		"\hspace{15pt} Phytomass Index [$ f(rain, rain^{2})$]  $\times$ Transhumant Past."	
label var n1_g_`v' 						"\hspace{15pt} Phytomass Index [$ f(rain, rain^{2})$]"	
label var g_`v'_X_herdXEApXn12 			"\hspace{15pt} Phytomass Index [$ f(rain, rain^{2})$]  $\times$ Transhumant Past."		
label var g_`v'							"\hspace{15pt} Phytomass Index [$ f(rain, rain^{2})$]"	
label var `v'_X_herdXEApXn12 			"\hspace{15pt} Phytomass Index [$ f(rain, rain^{2})$]   $\times$ Transhumant Past."			
label var `v' 							"\hspace{15pt} Phytomass Index [$ f(rain, rain^{2})$]"	
}

label var n1_prec_gpcc_X_Muslim  "\hspace{15pt}  Rain $\times$ Share Muslim"
label var g_prec_gpcc_X_Muslim  "\hspace{15pt}  Rain $\times$ Share Muslim"
label var prec_gpcc_X_Muslim  "\hspace{15pt}  Rain $\times$ Share Muslim"	
label var n1_prec_gpcc_X_Christian  "\hspace{15pt}  Rain $\times$ Share Christian"
label var g_prec_gpcc_X_Christian  "\hspace{15pt}  Rain $\times$ Share Christian"
label var prec_gpcc_X_Christian  "\hspace{15pt}  Rain $\times$ Share Christian"
label var incid_jihad_ucdp "I(Jihadist)"
label var incid_nonjihad_ucdp "I(Non-Jihadist)"	
label var year_X_herdXEApXn12 "\hspace{15pt} Year $\times$ Transhumant Pastoral"
label var year_X_n1_herdXEApXn12 "\hspace{15pt} Year $\times$ Transhumant Pastoral"
label var p_energy_X_herdXEApXn12 "\hspace{15pt} Price Index: Energy $\times$ Transhumant Pastoral"
label var p_energy_X_n1_herdXEApXn12 "\hspace{15pt} Price Index: Energy  $\times$ Transhumant Pastoral"
label var p_metmin_X_herdXEApXn12 "\hspace{15pt} Price Index: Metals and Minerals $\times$ Transhumant Pastoral"
label var p_metmin_X_n1_herdXEApXn12 "\hspace{15pt} Price Index: Metals and Minerals  $\times$ Transhumant Pastoral"
label var p_precmet_X_herdXEApXn12 "\hspace{15pt} Price Index: Precious Metals $\times$ Transhumant Pastoral"
label var p_precmet_X_n1_herdXEApXn12 "\hspace{15pt} Price Index: Precious Metals  $\times$ Transhumant Pastoral"
label var p_agri_X_herdXEApXn12 "\hspace{15pt} Price Index: Agriculture $\times$ Transhumant Pastoral"
label var p_agri_X_n1_herdXEApXn12 "\hspace{15pt} Price Index: Agriculture  $\times$ Transhumant Pastoral"
label var n1_prec_gpcc_X_EA_jh  "\hspace{15pt}  Rain $\times$ Jurisdictional Hierarchy"
label var g_prec_gpcc_X_EA_jh  "\hspace{15pt}  Rain $\times$ Jurisdictional Hierarchy"
label var prec_gpcc_X_EA_jh  "\hspace{15pt}  Rain $\times$ Jurisdictional Hierarchy"
label var n1_prec_gpcc_X_SL  "\hspace{15pt}  Rain $\times$ Segmentary Lineage"
label var g_prec_gpcc_X_SL  "\hspace{15pt}  Rain $\times$ Segmentary Lineage"
label var prec_gpcc_X_SL  "\hspace{15pt}  Rain $\times$ Segmentary Lineage"	
label var n1_prec_gpcc_X_EA_gods_4  "\hspace{15pt}  Rain $\times$ High Gods: Active, Not Supportive"
label var g_prec_gpcc_X_EA_gods_4  "\hspace{15pt}  Rain $\times$ High Gods: Active, Not Supportive"
label var prec_gpcc_X_EA_gods_4  "\hspace{15pt}  Rain $\times$ High Gods: Active, Not Supportive"	
label var n1_prec_gpcc_X_EA_gods_5  "\hspace{15pt}  Rain $\times$ High Gods: Active, Supportive"
label var g_prec_gpcc_X_EA_gods_5  "\hspace{15pt}  Rain $\times$ High Gods: Active, Supportive"
label var prec_gpcc_X_EA_gods_5  "\hspace{15pt}  Rain $\times$ High Gods: Active, Supportive"	


**************************************************
*		Save dataset 
**************************************************	
	
save 	"3_processed_data/processed_source.dta", replace

erase	"4_temp/MAP_missing_month.dta"
erase	"4_temp/MAP_missing.dta"
erase	"4_temp/MM_temp_month.dta"
erase	"4_temp/nbr1_cell_month.dta"
erase	"4_temp/nbr1_month.dta"
erase	"4_temp/processed_EPR_variable.dta"

**************************************************
*		End Log
**************************************************	
		
	log close
	cd "$folder"
	