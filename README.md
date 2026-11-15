# 240-Node Distribution System Data Generation

## Overview

This folder contains the MATLAB/OpenDSS implementation used to generate
the datasets for the 240-node distribution-system analytics developed
at Arizona State University.

The common data-generation framework supports:

- Topology Identification (TI)
- Distribution System State Estimation (SE)
- Topology Adaptation through Transfer Learning (TL)

The framework generates hourly loading scenarios, performs OpenDSS
power-flow simulations under selected network topologies, extracts
voltage and current phasors, and introduces PMU
measurement errors.

## Requirements
- MATLAB
- OpenDSS
- OpenDSS COM interface
- MATLAB Statistics and Machine Learning Toolbox

## Required Files
The data-generation program requires:
- The 240-node OpenDSS model
- `Master.dss`
- `Kernel_Model_4.mat`

`Kernel_Model_4.mat` contains the hourly load probability distributions
used for Monte Carlo operating-scenario generation.

## Configuration
Before executing `Data_Generation_240Node.m`, update the paths to:
1. The OpenDSS `Master.dss` file
2. `Kernel_Model_4.mat`

The following parameters can be configured in the MATLAB program:
- Number of Monte Carlo scenarios per hour
- Network topologies
- PMU measurement-error distribution

## Measurement Error Models
Three PMU measurement-error distributions are available:
1. Gaussian
2. Gaussian Mixture Model (GMM)
3. Laplacian

Only one measurement-error model should be active during each
data-generation run.

## State-Estimation Data Generation
For SE data generation, the default network topology is base topology unless the data is being generated for TL.

The primary generated datasets are:
- `X_Voltage_SE.csv`: voltage measurement inputs
- `X_Current_SE.csv`: current measurement inputs
- `Y_Voltage_SE.csv`: reference voltage states obtained from OpenDSS

## Topology-Identification Data Generation
For TI data generation, the feasible topology configurations are
simulated and the corresponding PMU measurements and topology labels
are generated. The MATLAB program identifies the lines that must be enabled for TI
data accumulation and output.

## Transfer-Learning Data Generation
The SE data-generation procedure can also be executed for changed
network topologies to generate datasets used for topology adaptation
through transfer learning.

## Sample Data
The `Sample_Data` directory contains representative subsets of the
generated SE, TI, and TL datasets. These samples preserve the original
column structure while including only a small number of operating
scenarios.

The complete datasets are not included in this repository because of
their size.
