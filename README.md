# Group_3_4CBLB10

MATLAB scripts for the engine data of group 3 (Hatz 1D90E, 1500 rpm).
Fuels: B7, HVO, OME 12.5% and OME 25%.

Works in MATLAB R2020b or newer, no toolboxes needed.

## Files

All work is done in `Engine_data_analysis`. `Example_Data_Set` is the example from the course and should not be changed.

- `Data_analysis_combined.m` - main script, runs all test points of one fuel
- `Fuel_comparison.m` - compares the four fuels, run it after the main script
- `Fuel_flow_error.m` - error of the fuel flow and the efficiency, run it after the main script
- `SOI_simple.m` - makes the list of SOIs for the SOI sweep in the lab
- `Functions/` and `Nasa/` - functions used by the scripts
- `Data/Test1_B7`, `Data/Test2_HVO`, `Data/Test3_OME12_5`, `Data/Test4_OME25` - test data per fuel

`Data_analysis_init.m`, `Data_analysis_init_jesse.m` and `Data_analysis_s2.m` are older versions. They are now part of `Data_analysis_combined.m`.

## Data

Each test folder needs:

- `*fdaq.txt` (fast daq): crank angle [deg], cylinder pressure [bar], injector signal
- `*sdaq.txt` (slow daq): fuel flow [g/s], intake temperature [°C], exhaust temperature [°C], intake pressure [bar], air flow [g/s]
- `Emissions.xlsx`: Load [bar], SOI [deg bTDC], CO2 [%], NOx [ppm], Soot [FSN], CO [%], HC [ppm], O2 [%]

In `Emissions.xlsx` the first row is the header and the script reads rows 2 to 13 (max 12 points). Leave a cell empty if something was not measured.

Load and SOI are read from the file name, so keep the names from the lab, for example:

```
20261123_0000009_group 3_3.0 bar_14soi_fdaq.txt
20261126_0000014_HVO_1500RPM_1.5_14_fdaq.txt
20261203_0000001_OME25_1500RPM_IMEP1.5_14_fdaq.txt
```

Every fdaq file needs one sdaq file with the same run number (the second number in the name).

## How to run

1. Put the data in the right test folder.
2. In `Data_analysis_combined.m`, under Settings, choose the fuel and the pegging method:
   ```matlab
   testName = 'Test1_B7';
   pegMode = 'ambient';   % or 'polytropic'
   ```
3. Run it. Do this for all four fuels.
4. Run `Fuel_comparison.m`.
5. Run `Fuel_flow_error.m`.

The first run of a fuel takes longer because the txt files are saved as .mat files. After that it is faster.

Set `showDiagnostics = true` to get extra checks for one test point (choose it with `diagPoint`).

## Results

`Data_analysis_combined.m` saves `Results_AllPoints.mat` and `Results_AllPoints.csv` in the test folder and makes 10 figures (pressure, pV diagrams, heat release, CA50, KPIs vs SOI, etc.).

The `Flag` column in the csv checks the data quality:
- 0 = ok
- 1 = IMEP more than 0.1 bar off the set load
- 2 = polytropic index of compression not between 1.25 and 1.35

`Fuel_comparison.m` saves in `Data`:
- `combined_valid_points.csv` - all points, with the reason if a point is not valid
- `best_SOI.csv` - best SOI per fuel and load
- `fig1` to `fig4` - the figures for the report

`Fuel_flow_error.m` saves in `Data`:
- `fuel_flow_error.csv` - error of every point (95%), within one test (`dEta`) and between tests (`dEta_total`)
- `fig5` and `fig6` - the fuel flow signal and the efficiency with error bars

A point is not valid if the flag is not 0, the COV of IMEP is above 6%, the measured SOI is more than 1 degree off, or it is in the list of removed points (`manualOut`).

## Fuel properties

The fuel properties are in `Data_analysis_combined.m` under Fuel properties. They are the same as the Fuel Properties sheet in `Reference data.xlsx` (on Canvas), so if you change one, change it in both.

## Notes

- There is no torque sensor, so efficiency and emissions are indicated values, not brake values (even though `CalculateKPI` uses the names Brake and BS).
- B7 and OME 12.5% were tested on engine 1, HVO and OME 25% on engine 2.
