% solving the basic scenario in OpenDss
% memo: secondary voltage phase base : 13800/sqrt(3)
clear
clc
close all

DSSObj = actxserver('OpenDSSEngine.DSS');
if ~DSSObj.Start(0)
    disp('Unable to start the OpenDSS Engine')
    return
end
DSSText = DSSObj.Text;
DSSCircuit = DSSObj.ActiveCircuit;
DSSBus = DSSCircuit.ActiveBus;
DSSLines = DSSCircuit.Lines;
DSSSolution = DSSCircuit.Solution;
DSSActiveCktElement = DSSCircuit.ActiveCktElement; 
DSSText.Command = 'Compile {C:\Users\felsheri\DOE Project\240 Node system\240-node system files\OpenDSS Model\OpenDSS Model (08.13.2020)\Master.dss}'; %change path accordnigly
DSSText.Command = 'Solve';
All_OpenDSS_voltages1 = DSSCircuit.AllBusVolts'; %Complex array of all bus voltages from most recent solution 915*2(real+imaginary parts)=1830
%240-Node System has 3 feeders, 240 nodes, 193 loads, 915 phases (each load may have 1,2 or 3 phases) 
%The above OPF solution is based on pre-existing load values in OpenDSS
%In the following, we want to consider realistic loading scenarios before solving OPF

%% Kernel file gets a PDF of each load behaviour to generate more samples
%Kernel file contains load behavior (Kernel distribution) for all 240 nodes in 240-node system for 24 hours
%we had 8760 samples before that were used to generate the PDFs now new samples are generated
load 'C:\Users\felsheri\DOE Project\240 Node system\Data Generation\Kernel_Model_4'
Load_interface = DSSCircuit.Loads;
all_bus_names = Load_interface.AllNames; %193 loads - All Load Names
rng(42);
MC_samples = 1500; %for generating SE data
MC_samples = 100; %for generating TI data

%Let's sample from Kernel distribution
for i = 1:24 %generating data for all hours
    counter = 1;
    for j = 1:size(Kernel_Model,2)  %returns the length of dimension 2 of Kernel_Model
        for k = 1:length(Kernel_Model{i,j})
            if ~strcmp(class(Kernel_Model{i,j}{k}),'double')   % this is for the buses which don't have load(Because we have 240 node but 193 of them are loads)
                all_buses_hourly_P{i}(counter,:) = random(Kernel_Model{i,j}{k},[1,MC_samples]);
                counter = counter +1;
            end
        end
    end
end

%% Generate reactive-power loading scenarios
% Reactive power is calculated from the sampled active power using:
% Q = P*tan(acos(PF)).
% A power factor between 0.90 and 0.95 is randomly assigned to each load.

for i = 1:length(all_buses_hourly_P)
    all_buses_hourly_Q{i} = all_buses_hourly_P{i}.*tan(acos(unifrnd(0.9,0.95,[size(all_buses_hourly_P{i},1) size(all_buses_hourly_P{i},2)])));
end
 
% Save P & Q Data 
P_all = [];
Q_all = [];

for h = 1:length(all_buses_hourly_P)
    % transpose so rows = MC samples, columns = loads
    P_all = [P_all; all_buses_hourly_P{h}'];
    Q_all = [Q_all; all_buses_hourly_Q{h}'];
end

writematrix(P_all, 'P_data_SE.csv');
writematrix(Q_all, 'Q_data_SE.csv');

%checking for negative values
for h = 1:length(all_buses_hourly_P)

    if any(all_buses_hourly_P{h}(:) < 0)
        fprintf('Negative P found at hour %d\n', h);
    end

    if any(all_buses_hourly_Q{h}(:) < 0)
        fprintf('Negative Q found at hour %d\n', h);
    end

end
%% Identifying the topologies
%%%%%%%%%%%%% list of circuit breakers%%%%%%%%%%%%%%%%%%
circuit_breaker{1} = 'CB_101';
circuit_breaker{2} = 'CB_102';
circuit_breaker{3} = 'CB_201';
circuit_breaker{4} = 'CB_202';
circuit_breaker{5} = 'CB_203';
circuit_breaker{6} = 'CB_204';
circuit_breaker{7} = 'CB_301';
circuit_breaker{8} = 'CB_302';
circuit_breaker{9} = 'CB_303';
% 84 Feasible Topologies
%Using incidence matrix of 240-node system and also some clustering-based
%methods, we can find those switch configurations for which the system is
%not split into islanded areas. Those acceptable/feasible topologies are as
%follows: (More info: incidence-lowa.m)
switch_configuration = [1,1,1,1,1,0,0,1,0;1,1,1,1,0,1,0,1,0;1,1,1,0,1,1,0,1,0;1,0,1,1,1,1,0,1,0;0,1,1,1,1,1,0,1,0;1,1,1,1,1,1,0,1,0;1,1,1,1,0,0,1,1,0;1,1,0,1,1,0,1,1,0;1,0,1,1,1,0,1,1,0;1,1,1,1,1,0,1,1,0;1,1,1,0,0,1,1,1,0;1,1,0,1,0,1,1,1,0;0,1,1,1,0,1,1,1,0;1,1,1,1,0,1,1,1,0;1,1,0,0,1,1,1,1,0;1,0,1,0,1,1,1,1,0;1,1,1,0,1,1,1,1,0;1,0,0,1,1,1,1,1,0;0,1,0,1,1,1,1,1,0;1,1,0,1,1,1,1,1,0;0,0,1,1,1,1,1,1,0;1,0,1,1,1,1,1,1,0;0,1,1,1,1,1,1,1,0;1,1,1,1,1,1,1,1,0;1,1,1,1,1,0,0,0,1;1,1,1,1,0,1,0,0,1;1,1,1,0,1,1,0,0,1;1,0,1,1,1,1,0,0,1;0,1,1,1,1,1,0,0,1;1,1,1,1,1,1,0,0,1;1,1,1,1,0,0,1,0,1;1,1,0,1,1,0,1,0,1;1,0,1,1,1,0,1,0,1;1,1,1,1,1,0,1,0,1;1,1,1,0,0,1,1,0,1;1,1,0,1,0,1,1,0,1;0,1,1,1,0,1,1,0,1;1,1,1,1,0,1,1,0,1;1,1,0,0,1,1,1,0,1;1,0,1,0,1,1,1,0,1;1,1,1,0,1,1,1,0,1;1,0,0,1,1,1,1,0,1;0,1,0,1,1,1,1,0,1;1,1,0,1,1,1,1,0,1;0,0,1,1,1,1,1,0,1;1,0,1,1,1,1,1,0,1;0,1,1,1,1,1,1,0,1;1,1,1,1,1,1,1,0,1;1,1,1,1,0,0,0,1,1;1,1,0,1,1,0,0,1,1;1,0,1,1,1,0,0,1,1;1,1,1,1,1,0,0,1,1;1,1,1,0,0,1,0,1,1;1,1,0,1,0,1,0,1,1;0,1,1,1,0,1,0,1,1;1,1,1,1,0,1,0,1,1;1,1,0,0,1,1,0,1,1;1,0,1,0,1,1,0,1,1;1,1,1,0,1,1,0,1,1;1,0,0,1,1,1,0,1,1;0,1,0,1,1,1,0,1,1;1,1,0,1,1,1,0,1,1;0,0,1,1,1,1,0,1,1;1,0,1,1,1,1,0,1,1;0,1,1,1,1,1,0,1,1;1,1,1,1,1,1,0,1,1;1,1,1,1,0,0,1,1,1;1,1,0,1,1,0,1,1,1;1,0,1,1,1,0,1,1,1;1,1,1,1,1,0,1,1,1;1,1,1,0,0,1,1,1,1;1,1,0,1,0,1,1,1,1;0,1,1,1,0,1,1,1,1;1,1,1,1,0,1,1,1,1;1,1,0,0,1,1,1,1,1;1,0,1,0,1,1,1,1,1;1,1,1,0,1,1,1,1,1;1,0,0,1,1,1,1,1,1;0,1,0,1,1,1,1,1,1;1,1,0,1,1,1,1,1,1;0,0,1,1,1,1,1,1,1;1,0,1,1,1,1,1,1,1;0,1,1,1,1,1,1,1,1;1,1,1,1,1,1,1,1,1];
%The above switch configurations are based on a different switch ordering resulted from that MATLAB code (incidence_lowa.m), however, we need to
%follow the exact switch ordering mentioned in OpenDSS file. Hence:
switch_configuration = switch_configuration(:,[1 ,4, 2, 5, 6, 7, 3, 8, 9]); % reordering the switch indeces, numbers of taken from the incidence matrix in other matlab file

%comment below when generating data for TI data
switch_configuration = [1,0,1,1,1,0,1,1,0];  %base topology
%uncomment below when generating SE data for different topologies (required in the Transfer Learning Work)
% switch_configuration = [1,1,1,1,1,0,1,1,0]; %T6
% switch_configuration = [1,1,1,0,1,0,1,1,0]; %T2
% switch_configuration = [1,1,1,0,1,1,0,0,1]; %T36
temp1_topology = []; 
temp2_topology = [];
temp3_topology = [];

%%
% Data are generated for each hour, selected topology, and Monte Carlo loading scenario. For SE, switch_configuration contains one topology
% For TI, switch_configuration contains all feasible topologies.
i_notconverged = 0;
%comment when generating data for TI
X_Voltage = [];   
X_current = [];   
Y_Voltage = [];   

for hour_idx = 1:24

    % uncomment below when generating data for TI
    % X_PMU_currents_hour = [];
    % Y_topology_hour     = [];
    for switch_row = 1:size(switch_configuration,1)

    clear All_OpenDSS_voltages2 vectorized_currents transformer_current I_line_bus_names Currents_DSS_Lines

for j = 1:MC_samples
    % Load_interface.First;
    DSSCircuit.Loads.First;
    clear DSSOBj DSSCircuit DSSActiveCktElement DSSLines DSSSolution 
    DSSText.Command = 'Compile {C:\Users\felsheri\DOE Project\240 Node system\240-node System_shiva\240-node System\DNN-SE\Data Generation\240-Node OpenDSS Model\Old\Master.dss}';
    DSSCircuit = DSSObj.ActiveCircuit;
    DSSLines = DSSCircuit.Lines;
    DSSActiveCktElement = DSSCircuit.ActiveCktElement;
    %% changing switch statuses
    i_Line = DSSLines.First;
    k=1;
    while i_Line > 0
        if DSSLines.name(1:2) == 'cb' %Specify the name of the Line element to set it active.
            if switch_configuration (switch_row, k) == 1  
                DSSText.Command = [[char('line.'), circuit_breaker{k}, char('.Bus2=')] DSSCircuit.Lines.bus2(1:end-6) '.1.2.3' ''];
            else
                DSSText.Command = [[char('line.'), circuit_breaker{k}, char('.Bus2=')] DSSCircuit.Lines.bus2(1:end-6) '.4.5.6' ''];
            end
            k = k+1;
        end
        i_Line = DSSLines.Next;
    end
    %%%
    for k = 1:length(all_bus_names)           % From the 1st bus with load to the last bus with load
        DSSText.command=[[char('load.'), all_bus_names{k}, char('.kW=')]  num2str(all_buses_hourly_P{hour_idx}(k,j)) ' kvar='  num2str(all_buses_hourly_Q{hour_idx}(k,j)) ''];                                                                              
    end
    

    DSSText.Command = 'Solve';
    All_OpenDSS_voltages2(:,j) = DSSCircuit.AllBusVolts'; %Complex array of all bus, node voltages from most recent solution which is after applying real power data from Kernel model to OpenDSS
    DSSSolution = DSSCircuit.Solution;
    if ~DSSSolution.Converged                       % Check whether the power flow computation converges
        i_notconverged = i_notconverged + 1;        % calculate the total number of unconverged power flow computations
    end
    %%%%%%% getting currents  :)
    i_Line = DSSLines.First;
    temp1 = length(DSSActiveCktElement.CurrentsMagAng); %Currents in magnitude, angle format as a variant array of doubles (some lines may be 2 phases so this vector will have 8 enties: each phase has magnitude and angle in both direstion)
    while i_Line > 0
        if length (DSSActiveCktElement.CurrentsMagAng) == temp1
            Currents_DSS_Lines(i_Line,:) = DSSActiveCktElement.CurrentsMagAng;
            I_line_bus_names{i_Line,1} = DSSLines.Bus1;
            I_line_bus_names{i_Line,2} = DSSLines.Bus2;
            I_line_bus_names{i_Line,3} = DSSActiveCktElement.DisplayName;
        else
            if length (DSSActiveCktElement.CurrentsMagAng) == 4
                if DSSLines.Bus1(end) == '1' 
                    Currents_DSS_Lines(i_Line,1:2) = DSSActiveCktElement.CurrentsMagAng(1:2);
                    Currents_DSS_Lines(i_Line,7:8) = DSSActiveCktElement.CurrentsMagAng(3:4);
                elseif DSSLines.Bus1(end) == '2'
                    Currents_DSS_Lines(i_Line,3:4) = DSSActiveCktElement.CurrentsMagAng(1:2);
                    Currents_DSS_Lines(i_Line,9:10) = DSSActiveCktElement.CurrentsMagAng(3:4);
                elseif DSSLines.Bus1(end) == '3'
                    Currents_DSS_Lines(i_Line,5:6) = DSSActiveCktElement.CurrentsMagAng(1:2);
                    Currents_DSS_Lines(i_Line,11:12) = DSSActiveCktElement.CurrentsMagAng(3:4);
                end
            elseif length (DSSActiveCktElement.CurrentsMagAng) == 8
                if DSSLines.Bus1(end-2:end) == "1.2"
                    Currents_DSS_Lines(i_Line,1:4) = DSSActiveCktElement.CurrentsMagAng(1:4);
                    Currents_DSS_Lines(i_Line,7:10) = DSSActiveCktElement.CurrentsMagAng(5:8);
                elseif DSSLines.Bus1(end-2:end) == "1.3"
                    Currents_DSS_Lines(i_Line,1:2) = DSSActiveCktElement.CurrentsMagAng(1:2);
                    Currents_DSS_Lines(i_Line,5:6) = DSSActiveCktElement.CurrentsMagAng(3:4);
                    Currents_DSS_Lines(i_Line,7:8) = DSSActiveCktElement.CurrentsMagAng(5:6);
                    Currents_DSS_Lines(i_Line,11:12) = DSSActiveCktElement.CurrentsMagAng(7:8);
                elseif DSSLines.Bus1(end-2:end) == "2.3"
                    Currents_DSS_Lines(i_Line,3:6) = DSSActiveCktElement.CurrentsMagAng(1:4);
                    Currents_DSS_Lines(i_Line,9:12) = DSSActiveCktElement.CurrentsMagAng(5:8);
                end 
            end
            I_line_bus_names{i_Line,1} = DSSLines.Bus1;
            I_line_bus_names{i_Line,2} = DSSLines.Bus2;
            I_line_bus_names{i_Line,3} = DSSActiveCktElement.DisplayName;
        end
        i_Line = DSSLines.Next;
    end
    vectorized_currents(:,j) = reshape(Currents_DSS_Lines',size(Currents_DSS_Lines,1)*size(Currents_DSS_Lines,2),1);
    % Each line is represented by 12 values: [IA_mag IA_ang IB_mag IB_ang IC_mag IC_ang] at each terminal
    % Missing phases are represented by zeros
    
    %% Extract feeder-head transformer currents
    % Transformer currents are included so feeder-head current measurements
    % can be used as PMU inputs
    temp = DSSCircuit.CktElements('transformer.sub_regulator_A');
    Reg_A = temp.CurrentsMagAng(1:6);
    temp = DSSCircuit.CktElements('transformer.sub_regulator_B');
    Reg_B = temp.CurrentsMagAng(1:6);
    temp = DSSCircuit.CktElements('transformer.sub_regulator_C');
    Reg_C = temp.CurrentsMagAng(1:6);
    transformer_current(:,j) = [Reg_A';Reg_B';Reg_C'];
    %%%%%%%%% getting currents
    iter_number = [j switch_row] %mc samples
end
transformer_current = transformer_current([1,2,7,8,13,14],:); % removing neutral and downstream current from the measurements.
transformer_current = [transformer_current;zeros(size(transformer_current,1),size(transformer_current,2))];%adding zeros to build a 12 bluck. The backstream currents are assumed to be zero because we don't use them, otherwise you have build them
%%  secondary transformer voltages
%secondary voltages have different voltage level and also voltage base
All_OpenDSS_NodeNames = DSSCircuit.AllNodeNames; %full name of each node in system in same order as returned by AllBusVolts, etc.
counter = 1;
temp = [];
bus_names_temp = All_OpenDSS_NodeNames; 
for i = 1:size(bus_names_temp,1)
    if bus_names_temp{i,1}(1) == 't' || bus_names_temp{i,1}(end) == '4'||bus_names_temp{i,1}(end) == '5'||bus_names_temp{i,1}(end) == '6'
        temp(counter) = i;
        counter = counter +1;
    end
end  
counter = 1;
for i = 1:length(temp)
    temp2(counter) = temp(i)*2-1;
    temp2(counter+1) = temp(i)*2;
    counter = counter + 2;
end
%% Remove source/high-voltage and secondary nodes
% The learning target contains the retained primary-system node voltages.
% Source/PCC and secondary-side nodes are excluded from the voltage state.
%comment all the voltage section in case of TI generation
PCC_index_remove = 1:6;  %removing Eq. source bus

total_buses_removed = [PCC_index_remove,temp2]; %% for removing high voltage bus as well as secondary nodes
counter = 1;
for i = 1:size(All_OpenDSS_voltages2,1)
    if ~ismember (i,total_buses_removed)
        All_OpenDSS_voltages(counter,:) = All_OpenDSS_voltages2(i,:);
        counter = counter +1;
    end
end
total_names_removed = [[1:3],temp]; %% for removing high voltage bus as well as secondary nodes

counter = 1;
for i = 1:length(All_OpenDSS_NodeNames)
    if ~ismember (i,total_names_removed)
        bus_names2(counter,1) = All_OpenDSS_NodeNames(i);
        counter = counter +1;
    end
end
All_OpenDSS_voltages2 = All_OpenDSS_voltages ;

%% Convert complex voltage array to polar
counter = 1;
for j = 1:MC_samples
    counter = 1;
    while counter <size(All_OpenDSS_voltages2,1)
        temp = All_OpenDSS_voltages2(counter,j)+1j*All_OpenDSS_voltages2(counter+1,j);
        All_Polar_Voltages(counter,j) = abs(temp);
        All_Polar_Voltages(counter+1,j) = rad2deg(angle(temp));
    counter = counter+2;
    end
end

%% Adding error to the input voltages
angle_error     = 0.0286;    % maximum phase-angle error [degrees]
magnitude_error = 0.05/100;  % magnitude-error parameter
TVE_error       = 0.05/100;  % maximum Total Vector Error (TVE)

temp = [];
temp1 = [];
temp2 = [];
temp3 = [];
temp4 = 1;    % to initialize the error and make sure while loop below iterates
targeted_voltage = All_Polar_Voltages;
targeted_voltage_rectangular = All_OpenDSS_voltages2;
for i = 1:size(targeted_voltage,2)
    counter = 1;
    while counter <= size(targeted_voltage,1)
        while temp4>TVE_error
        %For Gaussian Noise uncomment below
        % temp1 = normrnd(targeted_voltage(counter,i),magnitude_error*targeted_voltage(counter,i)/3);
        % temp2 = normrnd(targeted_voltage(counter+1,i),angle_error/3);
        % For GMM modeling uncomment below
        temp = targeted_voltage(counter,i)* magnitude_error*2;
        temp = linspace(targeted_voltage(counter,i)-temp , targeted_voltage(counter,i)+temp , 5);
        gm_mag = gmdistribution([temp(2);temp(3);temp(4)],[((temp(2)-temp(1))/3)^2],[1 1 1]); 
        temp = linspace(-angle_error,angle_error,5);
        gm_angle = gmdistribution([targeted_voltage(counter+1,i)+temp(2);targeted_voltage(counter+1,i);targeted_voltage(counter+1,i)+temp(4)],[((temp(2)-temp(1))/3)^2],[1 1 1]);  %GMM for erro modeling, numbers are manually assigned based on this paper Statistical Characterization of PMU Error for Robust WAMS Based Analytics
        temp1 = random(gm_mag,1);
        temp2 = random(gm_angle,1);
        %For LaPlacian noise uncomment below
        %b_mag = magnitude_error/3;     
        % b_ang = angle_error/3;       
        % u1 = rand - 0.5;
        % u2 = rand - 0.5;
% temp1 = targeted_voltage(counter,i) * (1 + (-b_mag * sign(u1) * log(1 - 2*abs(u1))));
% temp2 = targeted_voltage(counter+1,i) + (-b_ang * sign(u2) * log(1 - 2*abs(u2)));
        temp3 =  temp1*exp(1j*temp2*pi/180);
        temp4 = sqrt(((real(temp3)-targeted_voltage_rectangular(counter,i))^2+(imag(temp3)-targeted_voltage_rectangular(counter+1,i))^2)/(targeted_voltage_rectangular(counter,i)^2+targeted_voltage_rectangular(counter+1,i)^2));
        end
        All_Polar_Voltages_PMU_errornous(counter,i) = temp1;
        All_Polar_Voltages_PMU_errornous(counter+1,i) = temp2;
        counter = counter +2;
        temp4 = 1;
    end
    [465 i]
end

%% creating current input for neural netowrks

%adding transformer current to the lines currents
vectorized_currents = [vectorized_currents; transformer_current];
last_row = size(I_line_bus_names,1);
I_line_bus_names{last_row+1,1} = 'Xfmr.1.2.3';
I_line_bus_names{last_row+1,2} = 'bus1.1.2.3';
I_line_bus_names{last_row+1,3} = 'regulator_current';


All_Polar_Currents_PMU_final = vectorized_currents;   % use ALL currents as features
%%%%%%%%%%%%%%%%%%%%%%%%%%% fixing small OpenDSS value bug for current measurements 
% the below current removal works for SE
 counter = 1;
 for i = 1:size(All_Polar_Currents_PMU_final,1)
     if All_Polar_Currents_PMU_final(i,1) ~= 0 && All_Polar_Currents_PMU_final(i,2) ~= 0
         All_Polar_Currents_PMU_final(counter,:) = All_Polar_Currents_PMU_final(i,:);
         counter = counter +1;
     end
 end

%% making all currents zero for opened switches. Watch out for single phase laterals! This only works for three phase lines
% the below current removal works for TI
%Sometimes OpenDSS might not produce absolute zero for open lines, and just
%show a small value. In this case, we need to find these values and put
%them as zero! Because they can confuse our DNN model as the training
%input, specially phase angles which can vary within a positive/negative
%values. So we need to put those corresponding values (both magnitude and
%phase angle) as absolute ZERO!

temp = mean(All_Polar_Currents_PMU_final,2);
temp1 = find (abs(temp)<0.0001);
temp2 = find(rem(temp1,2));
All_Polar_Currents_PMU_final([temp1(temp2),temp1(temp2)+1],:)=0;

%%% Adding error to the current measurements
temp1 = [];
counter = 1;
for i =1:size(All_Polar_Currents_PMU_final,1)/2
    temp1  = All_Polar_Currents_PMU_final(2*i-1,:).*exp(1j*All_Polar_Currents_PMU_final(2*i,:)*pi/180);
    All_Polar_Currents_PMU_final_rectangular(counter,:) = real(temp1);
    All_Polar_Currents_PMU_final_rectangular(counter+1,:) = imag(temp1);
    counter = counter+2;
end

temp = [];
temp1 = [];
temp2 = [];
temp3 = [];
temp4 = 1;    % to initialize the error and make sure while loop below iterates
targeted_current = All_Polar_Currents_PMU_final; 
targeted_current_rectangular = All_Polar_Currents_PMU_final_rectangular; 
for i = 1:size(targeted_current,2)
    counter = 1;
    while counter <= size(targeted_current,1)
        while temp4>TVE_error
        %For Gaussian Noise uncomment below
        % temp1 = normrnd(targeted_current(counter,i),magnitude_error*targeted_current(counter,i)/3);
        % temp2 = normrnd(targeted_current(counter+1,i),angle_error/3);

        % For GMM modeling uncomment below
        temp = targeted_current(counter,i)* magnitude_error*2;
        temp = linspace(targeted_current(counter,i)-temp , targeted_current(counter,i)+temp , 5);
        gm_mag = gmdistribution([temp(2);temp(3);temp(4)],[((temp(2)-temp(1))/3)^2],[1 1 1]); 
        temp = linspace(-angle_error,angle_error,5);
        gm_angle = gmdistribution([targeted_current(counter+1,i)+temp(2);targeted_current(counter+1,i);targeted_current(counter+1,i)+temp(4)],[((temp(2)-temp(1))/3)^2],[1 1 1]);  %GMM for erro modeling, numbers are manuallt assigned based on this paper Statistical Characterization of PMU Error for Robust WAMS Based Analytics
        temp1 = random(gm_mag,1);
        temp2 = random(gm_angle,1);

        % For Laplace noise uncomment below
        % b_mag = 0.0005;    
        % b_ang = 0.0286;   
        % u1 = rand - 0.5;
        % u2 = rand - 0.5;
% temp1 = targeted_current(counter,i) * (1 + (-b_mag * sign(u1) * log(1 - 2*abs(u1))));
% temp2 = targeted_current(counter+1,i) + (-b_ang * sign(u2) * log(1 - 2*abs(u2)));

        temp3 =  temp1*exp(1j*temp2*pi/180);
        temp4 = sqrt(((real(temp3)-targeted_current_rectangular(counter,i))^2+(imag(temp3)-targeted_current_rectangular(counter+1,i))^2)/(targeted_current_rectangular(counter,i)^2+targeted_current_rectangular(counter+1,i)^2));
        end
        All_Polar_Currents_PMU_final_errornous(counter,i) = temp1;
        All_Polar_Currents_PMU_final_errornous(counter+1,i) = temp2;
        counter = counter +2;
        temp4 = 1;
    end
    [629 i]
end    

%removing zero angles after added measurment noise
temp = find (mean(All_Polar_Currents_PMU_final_errornous,2)==0);
All_Polar_Currents_PMU_final_errornous (temp+1,:) =0;

%Uncomment below for TI data generation
% X_PMU_currents_hour = [X_PMU_currents_hour; All_Polar_Currents_PMU_final_errornous'];   
% Y_topology_hour = [Y_topology_hour; repmat([switch_row, switch_configuration(switch_row,:)], MC_samples, 1)];
% 
% temp = 0;
% while isempty (temp) ==0
%     temp = find (All_Polar_Currents_PMU_final_errornous(:,1) ==0);
%     if length(temp) >1 && All_Polar_Currents_PMU_final_errornous(temp(1),1) == 0 && All_Polar_Currents_PMU_final_errornous(temp(2),1) ~= 0
%         All_Polar_Currents_PMU_final_errornous(temp(1):temp(1)+5,:) = 0;
%     end
%     temp = find (All_Polar_Currents_PMU_final_errornous(:,1) ==0);
% end

%comment below when generating data for TI
% Convert voltage magnitude to p.u and voltage phase angles to radian
Vbase1 = 13800/sqrt(3);

odd_counter = 1:2:size(All_Polar_Voltages_PMU_errornous,1);
even_counter = 2:2:size(All_Polar_Voltages_PMU_errornous,1);
All_Polar_Voltages_PMU_errornous(odd_counter,:) = All_Polar_Voltages_PMU_errornous(odd_counter,:)/Vbase1;
All_Polar_Voltages_PMU_errornous(even_counter,:) = All_Polar_Voltages_PMU_errornous(even_counter,:)*pi/180;

odd_counter = 1:2:size(All_Polar_Voltages,1);
even_counter = 2:2:size(All_Polar_Voltages,1);
All_Polar_Voltages(odd_counter,:) = All_Polar_Voltages(odd_counter,:)/Vbase1;
All_Polar_Voltages(even_counter,:) = All_Polar_Voltages(even_counter,:)*pi/180;

X_Voltage = [X_Voltage; All_Polar_Voltages_PMU_errornous'];        
Y_Voltage = [Y_Voltage; All_Polar_Voltages'];                       
X_current = [X_current; All_Polar_Currents_PMU_final_errornous']; 
    end  % switch_row

    % uncomment below for TI data generation
    % writematrix(X_PMU_currents_hour, ['X_TI_LaPlace_' num2str(hour_idx) '.csv']);
    % writematrix(Y_topology_hour,     ['Y_TI_LaPlace_' num2str(hour_idx) '.csv']);

end  % hour_idx
writematrix(X_Voltage, 'X_Voltage_SE.csv');
writematrix(X_current, 'X_Current_SE.csv');
writematrix(Y_Voltage, 'Y_Voltage_SE.csv');

%% mapping files
% Voltage_Index = table;
% Voltage_Index.NodePhase = bus_names2(:);
% Voltage_Index.Mag_Col = (1:length(bus_names2))'*2 - 1;
% Voltage_Index.Ang_Col = (1:length(bus_names2))'*2;
% 
% writetable(Voltage_Index, 'Voltage_Index_Map_SE_LaPlacian.csv');
% writecell(I_line_bus_names, 'Current_index_Map_SE_LaPlacian.csv');

% %
% T = readtable('Voltage_Index_Map_SE.csv');   
% 
% node = string(T.NodePhase);
% 
% isA = ~cellfun('isempty', regexp(node, '\.1$', 'once'));
% isB = ~cellfun('isempty', regexp(node, '\.2$', 'once'));
% isC = ~cellfun('isempty', regexp(node, '\.3$', 'once'));
% 
% A_mag = T(isA, {'NodePhase','Mag_Col'});
% A_ang = T(isA, {'NodePhase','Ang_Col'});
% 
% B_mag = T(isB, {'NodePhase','Mag_Col'});
% B_ang = T(isB, {'NodePhase','Ang_Col'});
% 
% C_mag = T(isC, {'NodePhase','Mag_Col'});
% C_ang = T(isC, {'NodePhase','Ang_Col'});
% 
% writetable(A_mag, 'PhaseA_Mag_Index.csv');
% writetable(A_ang, 'PhaseA_Ang_Index.csv');
% writetable(B_mag, 'PhaseB_Mag_Index.csv');
% writetable(B_ang, 'PhaseB_Ang_Index.csv');
% writetable(C_mag, 'PhaseC_Mag_Index.csv');
% writetable(C_ang, 'PhaseC_Ang_Index.csv');


% % Reduce X to UP direction only (keep cols 7:12 in each 12-col block)
% % Works on your saved files: X_TI_ALL_1.csv ... X_TI_ALL_24.csv
% 
% for hour_idx = 1:24
%     Xin = readmatrix(['X_TI_LaPlace_' num2str(hour_idx) '.csv']);  % size: 8400 x nCols
%     nCols = size(Xin,2);
% 
%     if mod(nCols,12) ~= 0
%         error('Hour %d: nCols=%d is not divisible by 12. Cannot apply 12-block slicing.', hour_idx, nCols);
%     end
% 
%     nBlocks = nCols/12;
%     keepCols = [];
%     for b = 1:nBlocks
%         base = (b-1)*12;
%         keepCols = [keepCols, base + (1:6)];
%     end
% 
%     Xup = Xin(:, keepCols);  % size: 8400 x (nBlocks*6)
%     writematrix(Xup, ['X_TI_LaPlace' num2str(hour_idx) '.csv']);
% end
% %% Build column map for reduced TI X (Terminal-1 only: cols 1:6 per 12-col block)
% % Assumes you already created files: X_TI_LaPlace1.csv ... X_TI_LaPlace24.csv
% % and you saved the line metadata as: Current_index_Map_TI.csv
% 
% % --- load metadata (no OpenDSS run needed)
% I_line_bus_names = readcell('Current_index_Map_TI.csv');  % {Bus1, Bus2, ElementName}
% 
% % --- read ONE reduced X file to infer column count
% X = readmatrix('X_TI_LaPlace1.csv');   % reduced file (Terminal-1 only)
% nCols = size(X,2);
% 
% Each line/element contributes 6 columns now (A_mag A_ang B_mag B_ang C_mag C_ang)
% if mod(nCols, 6) ~= 0
%     error('nCols=%d is not divisible by 6. Cannot map 6-col blocks.', nCols);
% end
% nBlocks = nCols / 6;
% 
% % The metadata must have one row per element (block)
% if size(I_line_bus_names,1) ~= nBlocks
%     error('I_line_bus_names rows (%d) != nBlocks inferred from X (%d).', size(I_line_bus_names,1), nBlocks);
% end
% 
% PhaseList = ["A","A","B","B","C","C"];
% QuantList = ["Mag","Ang","Mag","Ang","Mag","Ang"];
% 
% ColIndex = (1:nCols).';
% BlockIdx = repelem((1:nBlocks).', 6);
% PosInBlk = repmat((1:6).', nBlocks, 1);
% 
% ElementName = strings(nCols,1);
% Bus1        = strings(nCols,1);
% Bus2        = strings(nCols,1);
% 
% for b = 1:nBlocks
%     r0 = (b-1)*6;
%     Bus1(r0+(1:6))        = string(I_line_bus_names{b,1});
%     Bus2(r0+(1:6))        = string(I_line_bus_names{b,2});
%     ElementName(r0+(1:6)) = string(I_line_bus_names{b,3});
% end
% 
% Direction = repmat("Terminal1", nCols, 1);  % since you kept base+(1:6)
% 
% Phase    = repmat(PhaseList.', nBlocks, 1);
% Quantity = repmat(QuantList.', nBlocks, 1);
% 
% Tmap = table(ColIndex, BlockIdx, PosInBlk, ElementName, Bus1, Bus2, Direction, Phase, Quantity);
% 
% writetable(Tmap, 'X_TI_LaPlace_ColumnMap_Terminal1.csv');
% 
% Xin = readmatrix('X_Current_SE_LaPlacian.csv');   % size: N x nCols
% nCols = size(Xin, 2);
% 
% if mod(nCols, 12) ~= 0
%     error('nCols=%d is not divisible by 12. Cannot apply 12-block slicing.', nCols);
% end
% 
% nBlocks = nCols / 12;
% 
% keepCols = zeros(1, nBlocks * 6);
% idx = 1;
% for b = 1:nBlocks
%     base = (b-1) * 12;
%     keepCols(idx:idx+5) = base + (1:6);   % Terminal 1 (Bus1-side)
%     idx = idx + 6;
% end
% 
% Xterm1 = Xin(:, keepCols);  % size: N x (nBlocks*6)
% 
% writematrix(Xterm1, 'X_Current_SE_LaPlaciann.csv');
% 
% %%
% Vbase1 = 13800/sqrt(3);
% 
% Y = readmatrix('Y_Voltage_SE.csv');   % currently: Volts + degrees
% 
% oddCols  = 1:2:size(Y,2);
% evenCols = 2:2:size(Y,2);
% 
% Y(:,oddCols)  = Y(:,oddCols) / Vbase1;      % pu
% Y(:,evenCols) = Y(:,evenCols) * pi/180;     % radians
% 
% writematrix(Y, 'Y_Voltage_SE_pu_rad.csv');
% % 