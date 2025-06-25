
clear ; close all ; clc ;

if ~isempty(instrfind)
    fclose(instrfind);
end

%% Establish Connections
instrument = 0 ; % 0 for keithley, 1 for keysight

if instrument == 0
    %(for the Keithley/Zeiss)
    % establish keithley 1 (USB connection, K2450)
    keith=visa('ni',['USB0:' ...
        ':0x05E6::0x2450::04365292::INSTR']);
    fopen(keith);
    fprintf(keith,'*RST');
    fprintf(keith,':SOUR:FUNC CURR');
    fprintf(keith,':SOUR:CURR:RANGE 50e-3'); % source; this is why fprintf writes current later
    fprintf(keith,':SOUR:CURR:VLIMIT 40');
    fprintf(keith,':SENS:FUNC "VOLT"'); % measure; this is why fscanf reads voltage later
    fprintf(keith,':SENS:VOLT:RANG 40');
    
    % establish connections to digilent meter 
     s = daq.createSession('digilent');
     ch1 = addAnalogInputChannel(s,'AD1',1,'Voltage');
     ch2 = addAnalogInputChannel(s,'AD1',2,'Voltage');
     
     s.Rate = 100;
     s.DurationInSeconds = 0.5;
    
elseif instrument == 1
    %(for the Keysight/Nikon)
    
    % Initialize Keysight E36312A supply for voltage stimulation (USB connection)
    
    % NAMING EVERYTHING LIKE THE KEITHLEY CODE JUST FOR CONSISTENCY, BUT
    % THIS IS FOR THE KEYSIGHT
    
    keith=visa('ni','USB0::10893::4354::MY58260495::0::INSTR'); % change for your instrument
    
    fopen(keith);
    fprintf(keith,'*RST');
    
    fprintf(keith,'INST:NSEL 2');
    %fprintf(keith,'SOUR:CURR:LEV 100e-3');
    fprintf(keith, 'CURR 0.1');
    fprintf(keith, 'VOLT 25');
    fprintf(keith, 'OUTPut OFF');
    %fprintf(keith,'MEAS:CURR');
    
%     fprintf(keith,'INST CH3');
%     fprintf(keith,'SOUR:CURR:LEV 100e-3');
%     fprintf(keith,'MEAS:CURR');
    
    % Initialize Digilent Analog Discovery 2 digital multimeter
    % daqreset;
    s = daq.createSession('digilent');
    ch1 = addAnalogInputChannel(s,'AD1',1,'Voltage');
    ch2 = addAnalogInputChannel(s,'AD1',2,'Voltage');
    
    s.Rate = 10 ;
    s.DurationInSeconds = 1 ;

    % [data, startTime] = read(dq, seconds(0.5));
    
end


%% Input desired control, current, relaxation
% set up.  To change your stimulus strength and duration, edit the
% "currents" and "times" arrays.  
secPerMin = 60; % conversion from minutes to seconds;
currents = [0 3E-3 0]; % current array in amps
times = [18 60 60]*secPerMin; % time array in minutes
IX = double.empty; % current array to be populateds
t = 1:1:(sum(times)); % indexed time array in seconds
time = max(t); % used later to terminate keithley call

% populate the current array, IX
for jj = 1:1:length(currents)
    for ii = 1:1:times(jj)
        IX = [IX currents(jj)];
    end
end

% graphically check your plan
plot(t/secPerMin, IX)
ylabel('Current (Amps)');
xlabel('time (minutes)');

hold on;

% Draw vertical lines where currents switch
for i = 1:numel(times)
    A = cumsum(times);
    xline(A(i)/secPerMin, 'k--'); % 'k--' specifies a black dashed line
end

title('Proposed current vs time')   

%% Run control loop

vkeith1 = [];
ikeith1 = [];


vx=[];
ix=[];
tt=[];
verrx=[];


t0 = datetime('now');
t1 = datetime('now');

timelapse = t1 - t0;
figure;
while seconds(timelapse) < time
    if instrument == 0 %keithley
    tk = seconds(timelapse);
    ttemp = t(t<=tk); % vector of time indices lower than the elapsed time
    
    %vtarget_x = VX(t==k);
    if tk < 1
        itarget_x = IX(1);
    else
        k = ttemp(end);  % k is the closest time point to the present time lapse
        itarget_x = IX(k);
    end
   
    data = startForeground(s);
    vread = mean(data(:,1)); % oscilloscope reading
    
    if itarget_x == 0
        fprintf(keith, 'OUTP OFF');
    else
        fprintf(keith,'OUTP ON');    
        fprintf(keith,sprintf('SOUR:CURR:LEV %f',itarget_x)); %fprintf writes
    end
    
   
    
    fprintf(keith, 'MEAS:CURR?');
    ikeith1 = [ikeith1; str2double(fscanf(keith))]; %fscanf reads
    fprintf(keith, 'MEAS:VOLT?');
    vkeith1 = [vkeith1; str2double(fscanf(keith))]; %fscanf reads
   
    end
    
    if instrument == 1
            tk = seconds(timelapse);
    ttemp = t(t<=tk); % vector of time indices lower than the elapsed time
    
    %vtarget_x = VX(t==k);
    if tk < 1
        itarget_x = IX(1);
    else
        k = ttemp(end);  % k is the closest time point to the present time lapse
        itarget_x = IX(k);
    end
   
    data = startForeground(s);
    vread = mean(data(:,1)); % oscilloscope reading
    fprintf(keith, 'INST:NSEL 2');
    
    if itarget_x == 0
        fprintf(keith, 'OUTP OFF');
    else
        fprintf(keith, 'INST:NSEL 2');
        fprintf(keith,'OUTP ON');    
        fprintf(keith, ['CURR ' num2str(itarget_x)]);
    end
    
%     fprintf(keith,sprintf(':SOUR:CURR:LEV %f',itarget_x)); %fprintf writes
   
    
%     fprintf(keith,':READ?');
    fprintf(keith, 'MEAS:VOLT?');
    vkeith1 = [vkeith1; str2double(fscanf(keith))]; %fscanf reads
    fprintf(keith, 'MEAS:CURR?');
    ikeith1 = [ikeith1; str2double(fscanf(keith))]; %fscanf reads
    end
    
    vx = [vx; vread];
    ix = [ix; itarget_x];
    tt = [tt; tk];
    
    fprintf('\nTime: %.2f sec of %.2f sec', seconds(timelapse), time) %.2 must be the decimals
    fprintf('\n(ix): (%e) A',itarget_x);
    fprintf('\n(vx): (%.2f) V',vread);
    hold on;
    if (floor(mod(tk,10))<=1)
        subplot(311)
        plot(tt./3600,vx,'r');
        xlim([0 max(tt)./3600+.001]);
        ylabel('Channel Voltage');
        subplot(312)
        plot(tt./3600,vkeith1,'b');
        xlim([0 max(tt)./3600+.001]);
        ylabel('System Voltage');
        xlabel('T (h)');
        subplot(313)
        plot(tt./3600,ix,'m');
        plot(tt./3600,ikeith1,'g');
        xlim([0 max(tt)./3600+.001]);
        ylabel('Current command and recorded');
        xlabel('T (h)');
    end

    pause(.2);

    t1 = datetime('now');
    timelapse = t1 - t0;
    
   
end


fprintf(keith,'OUTP OFF');


%% Save figure

saveas(gcf,[date '_stim.fig']) ;
%%
subplot(311)
        plot(tt/3600,vx,'r');
        xlim([0 max(tt)/3600+.001]);
        ylabel('Channel Voltage');
        subplot(312)
        plot(tt/3600,vkeith1,'b');
        xlim([0 max(tt)./3600+.001]);
        ylabel('System Voltage');
        xlabel('T (h)');
        subplot(313)
        plot(tt/3600,ix,'m');
        plot(tt/3600,ikeith1,'g');
        xlim([0 max(tt)./3600+.001]);
        ylabel('Current command and recorded');
        xlabel('T (h)');