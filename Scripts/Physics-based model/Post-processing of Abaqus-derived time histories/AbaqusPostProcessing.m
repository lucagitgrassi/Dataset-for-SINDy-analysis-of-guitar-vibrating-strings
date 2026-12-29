%% --------- POST-PROCESSING OF ABAQUS-DERIVED HISTORY OUTPUTS --------- %%
 
%% Phase 0.1 - Close windows, clear command line and workspace

clear; close all; clc;

%% Phase 0.2 - Figure style definition

% ===== Default figure style =====
set(groot, 'DefaultFigureWindowState', 'maximized');
set(groot, 'DefaultFigureUnits', 'normalized');

% ===== Default text style =====
set(groot, 'DefaultTextInterpreter', 'latex');
set(groot, 'DefaultLegendInterpreter', 'latex');
set(groot, 'DefaultAxesTickLabelInterpreter', 'latex');

% ===== Default font sizes =====
set(groot, 'DefaultAxesFontSize', 30);                      
set(groot, 'DefaultAxesLabelFontSizeMultiplier', 1.0);      
set(groot, 'DefaultAxesTitleFontSizeMultiplier', 30/26);    
set(groot, 'DefaultLegendFontSize', 30);                    

% ===== Default plot style =====
set(groot, 'DefaultLineLineWidth', 2); 

%% Phase 0.3 - Output folder for the plots

% ----------------------------- EDITABLE -------------------------------- %

% generate the save path for the images
endpath = fullfile('C:\Users\DefaultUser', ...
                    'Default', ...
                    'Path');

% output folder for the plots
outdir = fullfile(endpath, 'outputPlots_FFT_09122026');

% --------------------------- END EDITABLE ------------------------------ %

if ~exist(outdir,'dir'); mkdir(outdir); end

%% Phase 0.4 - Image saving format

% images will be saved in two separate formats: .fig and a format
% chosen by the user. 

% ----------------------------- EDITABLE -------------------------------- %

% image format chosen by the user - '.png' and '.eps' are recommended
% for importing into Overleaf. 
imagesaveformat = '.png';

% image resolution in DPI - 400 is recommended. 
dpi = 400; 

% --------------------------- END EDITABLE ------------------------------ %

%% Phase 1.1 - Import of the .csv files and time histories plots

% ----------------------------- EDITABLE -------------------------------- %

% Name of the folder containing the .csv files, relative to the folder
% where this .m script is located
csvfoldername = 'ShortSim_csv';

% --------------------------- END EDITABLE ------------------------------ %

% Locate the script directory and build the path to the CSV files
csvFolder    = fullfile(endpath, csvfoldername);

% Search for CSV files in the chosen folder
files = dir(fullfile(csvFolder, '*.csv'));
if isempty(files)
    error('No CSV file was found in the folder: %s', csvFolder);
end
fprintf('Found %d CSV file(s) in "%s":\n', numel(files), csvFolder);
for k = 1:numel(files)
    fprintf('  %s\n', files(k).name);
end

% Initialize the structure that will hold the signals
data = struct();

for k = 1:numel(files)

    % Name and absolute path of the current CSV file
    fileName     = files(k).name;
    fullFileName = fullfile(files(k).folder, fileName);
    % Name of the signal associated with the file
    [~, baseName, ~] = fileparts(fileName);
    switch baseName
        case '216'
            signalName = 'antinode of mode 1';
        case '180'
            signalName = 'antinode of mode 2';
        case '25'
            signalName = 'antinode of mode 3';
        case '19'
            signalName = 'antinode of mode 4';
        case '159'
            signalName = 'antinode of mode 5';
        otherwise
            signalName = ['Node ' baseName];
    end

    % Turn the signal name into a valid MATLAB field name
    fieldName = matlab.lang.makeValidName(signalName);

    % Open the file using its full path
    fid = fopen(fullFileName, 'r');
    if fid == -1
        warning('Unable to open %s. File skipped.', fullFileName);
        continue;
    end

    % Ensure the file is closed even if an error occurs
    cleanupObj = onCleanup(@() fclose(fid));

    % Skip the first three header lines
    for i = 1:3
        fgetl(fid);
    end

    % Read the first two numeric columns
    C = textscan(fid, '%f%f', ...
        'MultipleDelimsAsOne', true, ...
        'CollectOutput', true);

    % Safely close only the current file
    clear cleanupObj
    
    % Check the validity of the content read
    if isempty(C) || isempty(C{1}) || size(C{1}, 2) < 2
        warning('%s does not contain two numeric columns. File skipped.', fileName);
        continue;
    end

    % Keep only the finite rows
    M = C{1}(:, 1:2);
    M = M(all(isfinite(M), 2), :);

    if size(M, 1) < 2
        warning('%s contains fewer than two valid points. File skipped.', fileName);
        continue;
    end

    % Time referred to the first sample, and signal
    t = M(:, 1) - M(1, 1);
    x = M(:, 2)/1.27164;

    % Store in the "data" structure
    data.(fieldName).name      = signalName;
    data.(fieldName).file      = fileName;
    data.(fieldName).fullpath  = fullFileName;
    data.(fieldName).time      = t;
    data.(fieldName).amplitude = x;
    fprintf('\n%s: %d points, t = %.6g ... %.6g s\n', ...
        signalName, numel(t), min(t), max(t));

    % Time-history plot
    fig = figure('Color', 'w', 'Name', signalName);

    % small correction: 
    plot(t, x);
    xlabel('Time [s]');
    ylabel('Oscillation amplitude [mm]');
    title(sprintf('Simulation time history - %s', signalName), ...
        'Interpreter', 'latex');
    grid minor;
    box on;

    % Save the image in the chosen format
    currentImageFilename = fullfile(outdir, ...
        sprintf('%s_timeAnalysis.%s', fieldName, imagesaveformat));
    exportgraphics(fig, currentImageFilename, 'Resolution', dpi);

    % Save the editable MATLAB figure.
    % The name contains "fieldName" so earlier figures are not overwritten.

    currentFigFilename = fullfile(outdir, ...
        sprintf('%s_timeAnalysis.fig', fieldName));
    savefig(fig, currentFigFilename);

    % Close the figure
    close(fig);

end

%% Phase 2 - DFT of History Outputs and related plots

% ----------------------------- EDITABLE -------------------------------- %

% Desired sample rate during the dynamic,implicit simulation. 
fs = 48000; %[Hz]

% ------------------------------------------------------------ PLOT OPTIONS

% FFT segment durations [s]. Each segment starts at t = 0.
segmentDurations = [0.25];

% Window names and function handles.
windowNames = {'Hann'}; % i.e. {'Hann','Hamming','Rectangular'};
windowFuncs = {@hann};  % i.e. {@hann,@hamming,@rectwin};

% gain adjustment accounting for window application.
windowCoherentGain = [0.50]; % previously [0.50 0.54 1.00];

% Plot style: 0 = logarithmic frequency axis, 1 = linear frequency axis.
figureFormat = 0;

% Frequency and amplitude limits.
fLimLeft  = 200;
fLimRight = 1750;
dBLim     = -160;

% Frequency-axis tick labels.
% Leave a vector empty when a group is not required.

baseTicks = [];
customTicks1 = [];
customTicksColor1 = [1 0.5 0];
customTicksLabel1 = 'Frequencies affected by electrical disturbance';
customTicks2 = 329.63;
customTicksColor2 = 'r';
customTicksLabel2 = 'Tuning frequency of the high-E string';
customTicks3 = [659.26 988.89 1318.52 1648.15];
customTicksColor3 = 'k';
customTicksLabel3 = 'High E string higher-order modes';

% Tick/font/export settings.
xAxisFontSizeFFT = 24;
numberOfTicks = 10;       % Used only when baseTicks is empty.

% --------------------------- END EDITABLE ------------------------------ %

fieldNames = fieldnames(data);
if isempty(fieldNames)
    error('No valid signal was imported.');
end

% Reconstruction of the exact time axis: the CSV times are rounded
% to 6 significant digits, whereas the samples are actually equally spaced.
dtNominal = 1/fs;

for ii = 1:numel(fieldNames)

    fieldName  = fieldNames{ii};
    signalName = data.(fieldName).name;
    x = data.(fieldName).amplitude;

    % Consistency check: the mean time per sample must match dtNominal
    t = data.(fieldName).time;
    dtMean = (t(end)-t(1))/(numel(t)-1);
    fprintf('%s: mean dt = %.6e s (nominal %.6e s)\n', ...
        signalName, dtMean, dtNominal);
    xUniform = x(:);
    tUniform = (0:numel(xUniform)-1).' * dtNominal;
    data.(fieldName).timeUniform      = tUniform;
    data.(fieldName).amplitudeUniform = xUniform;
    data.(fieldName).fsUniform        = fs;
    data.(fieldName).dtUniform        = dtNominal;

    for jj = 1:numel(segmentDurations)
        Tseg = segmentDurations(jj);
        % Number of samples in the requested segment.
        N = min(round(Tseg*fs), numel(xUniform));
        if N < 2
            warning('%s: segment %.3g s is too short.', signalName, Tseg);
            continue;
        end
        y = xUniform(1:N);
        y = y - mean(y, 'omitnan');
        for kk = 1:numel(windowFuncs)
            w = windowFuncs{kk}(N);
            yWin = y .* w;
            Y = fft(yWin);
            % One-sided spectrum.
            nPositive = floor(N/2) + 1;
            
            % Frequency axis: force column vector.
            f = (0:nPositive-1).' * (fs/N);
            f = f(:);
            
            % Amplitude spectrum: force column vector.
            A = abs(Y(1:nPositive));
            A = A(:);
            
            % Window amplitude correction.
            A = 2*A/(N*windowCoherentGain(kk));
            A(1) = A(1)/2;
            
            if rem(N,2) == 0
                A(end) = A(end)/2;
            end
            
            % Logical mask: now f and A have identical shape and length.
            valid = (f > 0) & (A > 0) & isfinite(A);
            results(ii,jj,kk).frequency    = f(valid);
            results(ii,jj,kk).amplitudeDB  = 20*log10(A(valid));
            results(ii,jj,kk).fs           = fs;
            results(ii,jj,kk).N            = N;
            results(ii,jj,kk).dtNominal    = dtNominal;
        end
    end
end

% DFT PLOTS GENERATION ----------------------------------------------------

allCustomTicks = [customTicks1(:);customTicks2(:);customTicks3(:)];
allCustomTicks = allCustomTicks(isfinite(allCustomTicks) & allCustomTicks > 0);

if isempty(baseTicks)
    tickCandidates = unique([fLimLeft; allCustomTicks; fLimRight]);
    if isempty(allCustomTicks)
        tickCandidates = logspace(log10(fLimLeft),log10(fLimRight),numberOfTicks).';
    end
else
    tickCandidates = unique(baseTicks(:));
end
sortedTicks = sort(tickCandidates(tickCandidates >= fLimLeft & tickCandidates <= fLimRight));

for ii = 1:numel(fieldNames)
    fieldName = fieldNames{ii};
    signalName = data.(fieldName).name;

    for jj = 1:numel(segmentDurations)
        Tseg = segmentDurations(jj);
        for kk = 1:numel(windowNames)
            if ~isfield(results(ii,jj,kk),'frequency') || isempty(results(ii,jj,kk).frequency)
                continue;
            end
            f = results(ii,jj,kk).frequency;
            aDB = results(ii,jj,kk).amplitudeDB;
            keep = f >= fLimLeft & f <= fLimRight & aDB >= dBLim;
            f = f(keep); aDB = aDB(keep);
            if isempty(f); continue; end

            fig = figure('Color','w','Name',sprintf('%s - FFT',signalName));
            ax = axes(fig); hold(ax,'on');
            if figureFormat == 1
                plot(ax,f,aDB,'LineWidth',2);
            else
                semilogx(ax,f,aDB,'LineWidth',2);
            end
            ax.XAxis.FontSize = xAxisFontSizeFFT;
            xlabel(ax,'Frequency [Hz]');
            ylabel(ax,'Amplitude [dB]');
            title(ax,sprintf('FFT of %s - First %.3g s - %s window', ...
                signalName,Tseg,windowNames{kk}),'Interpreter','latex');
            xlim(ax,[fLimLeft fLimRight]);
            ylim(ax,[dBLim 0]);
            xticks(ax,sortedTicks);
            grid(ax,'on'); box(ax,'on');

            legendHandles = gobjects(0);
            legendLabels = {};
            [legendHandles,legendLabels] = addTickGroup(ax,customTicks1, ...
                customTicksColor1,customTicksLabel1,legendHandles,legendLabels,dBLim);
            [legendHandles,legendLabels] = addTickGroup(ax,customTicks2, ...
                customTicksColor2,customTicksLabel2,legendHandles,legendLabels,dBLim);
            [legendHandles,legendLabels] = addTickGroup(ax,customTicks3, ...
                customTicksColor3,customTicksLabel3,legendHandles,legendLabels,dBLim);
            if ~isempty(legendHandles)
                legend(ax,legendHandles,legendLabels,'Location','best');
            end

            [~,baseName,~] = fileparts(data.(fieldName).file);
            safeWindowName = matlab.lang.makeValidName(windowNames{kk});
            imageName = sprintf('%s_FFT_%.3gs_%s.%s', ...
                baseName,Tseg,safeWindowName,imagesaveformat);
            exportgraphics(ax,fullfile(outdir,imageName),'Resolution',dpi);
            savefig(fig,fullfile(outdir,sprintf('%s_FFT_%.3gs_%s.fig', ...
                baseName,Tseg,safeWindowName)));
            close(fig);
        end
    end
end

fprintf('\nAnalysis completed. Results saved in:\n%s\n',outdir);

% PLOT GENERATION END -----------------------------------------------------

%% Local function for ticks generation

function [handles,labels] = addTickGroup(ax,ticks,color,label,handles,labels,yMin)
    if isempty(ticks); return; end
    ticks = ticks(isfinite(ticks) & ticks > 0);
    if isempty(ticks); return; end
    h = gobjects(1,1);
    for n = 1:numel(ticks)
        if n == 1
            h = xline(ax,ticks(n),'--','LineWidth',1.5,'Color',color, ...
                'HandleVisibility','on');
        else
            xline(ax,ticks(n),'--','LineWidth',1.5,'Color',color, ...
                'HandleVisibility','off');
        end
    end
    handles(end+1) = h;
    labels{end+1} = label;
end