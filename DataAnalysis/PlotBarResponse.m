function PlotBarResponse(SessionData, varargin)
    % PlotBarResponse - Plot bar response from SessionData
    % 
    % This function plots response rates by stimulus condition and catch trials.
    % Each bar shows the total response rate, with stacked segments indicating
    % the proportion of left-side responses and right-side responses.
    %
    % Inputs:
    %   SessionData - Session data structure
    %   Optional name-value pairs:
    %     'FigureHandle' - figure handle for the plot (optional, for activation in online mode)
    %     'Axes' - axes handle for the plot (optional, if not provided, creates new figure)
    %     'FigureName' - name for new figure if axes not provided (default: 'Response Rate by Condition')
    %     'GroupBy' - 'all' (default), 'vibration', or 'sound'. The latter
    %       two pool trials across the ignored modality, including trials
    %       where the selected modality is absent. Catch trials stay separate.
    %       Vibration is grouped by frequency, amplitude and available type.
    %       Sound is grouped by the available intensity, type, modulation,
    %       frequency, noise-density and tone-envelope columns. Constant
    %       secondary sound parameters and constant AM intensity are omitted
    %       from axis labels; silent sound has no label.
    %
    % Usage:
    %   PlotBarResponse(SessionData);
    %   PlotBarResponse(SessionData, 'FigureHandle', customPlotFig);
    %   PlotBarResponse(SessionData, 'FigureHandle', customPlotFig, 'Axes', customAxes);
    %   PlotBarResponse(SessionData, 'GroupBy', 'sound');
    
    % Parse optional inputs
    p = inputParser;
    addParameter(p, 'FigureHandle', [], @(x) isempty(x) || isgraphics(x, 'figure'));
    addParameter(p, 'Axes', [], @(x) isempty(x) || isgraphics(x, 'axes'));
    addParameter(p, 'FigureName', 'Response Rate by Condition', @ischar);
    addParameter(p, 'GroupBy', 'all', @(x) (ischar(x) || (isstring(x) && isscalar(x))) && ...
        any(strcmpi(x, {'all', 'vibration', 'sound'})));
    parse(p, varargin{:});
    
    customPlotFig = p.Results.FigureHandle;
    ax = p.Results.Axes;
    customAxes = ~isempty(ax);
    figureName = p.Results.FigureName;
    groupBy = lower(char(p.Results.GroupBy));
    
    % Activate figure if provided (for online mode)
    if ~isempty(customPlotFig) && isvalid(customPlotFig)
        figure(customPlotFig);
    end
    
    % Create axes if not provided (offline mode)
    if isempty(ax)
        figure('Name', figureName, 'Position', [100 100 1000 600]);
        ax = axes('OuterPosition', [0 0 1 1], 'PositionConstraint', 'outerposition');
    end
    
    % Check if data exists
    if ~isfield(SessionData, 'RawEvents') || ~isfield(SessionData.RawEvents, 'Trial')
        warning('SessionData.RawEvents.Trial not found');
        cla(ax);
        text(ax, 0.5, 0.5, 'No data available', ...
            'HorizontalAlignment', 'center', 'FontSize', 14);
        if ~isempty(customPlotFig)
            drawnow;
        end
        return;
    end
    
    % Get number of trials
    nTrials = length(SessionData.RawEvents.Trial);
    
    % Check if there are any trials
    if nTrials == 0
        warning('No trials found in SessionData');
        cla(ax);
        text(ax, 0.5, 0.5, 'No trials available', ...
            'HorizontalAlignment', 'center', 'FontSize', 14);
        if ~isempty(customPlotFig)
            drawnow;
        end
        return;
    end
    
    % Extract trial information
    if isfield(SessionData,"IsCatchTrial")
        isCatchTrial = logical(SessionData.IsCatchTrial(1:nTrials));
        isCatchTrial = isCatchTrial(:);
    else
        isCatchTrial = false(nTrials, 1);
    end
    
    % Get vibration frequencies and amplitudes from StimTable(if it is in SessionData)
    if ~isfield(SessionData,"StimTable")
        % remake the StimTable from LeftRightSeq, CurrentSide
        currentSideArray = SessionData.CurrentSide;
        T1 = SessionData.LeftRightSeq.LowFreqTable;  
        T2 = SessionData.LeftRightSeq.HighFreqTable;
        % counter
        t1_row = 1;
        t2_row = 1;
    
        StimTable = table();
        
        for i = 1:length(currentSideArray)
            if currentSideArray(i) == 1
                StimTable(i, :) = T1(t1_row, :);
                t1_row = t1_row + 1;  
            elseif currentSideArray(i) == 2
                StimTable(i, :) = T2(t2_row, :);
                t2_row = t2_row + 1;  
            end
        end
        
    else
        StimTable = SessionData.StimTable;
    end
    if height(StimTable) < nTrials
        error('PlotBarResponse:MissingStimulusRows', ...
            'StimTable has fewer rows than recorded trials.');
    end
    StimTable = StimTable(1:nTrials, :);
    [conditionIndex, xLabels] = stimulusConditions(StimTable, isCatchTrial, groupBy);
    nConditions = numel(xLabels);
    conditions = zeros(nConditions, 3); % [total, left responses, right responses]
    % Add catch condition
    catchCondition = [0, 0, 0];

    
    % Process each trial to determine responses
    for trialNum = 1:nTrials
        if trialNum > length(SessionData.RawEvents.Trial)
            continue;
        end
        
        % Get trial data
        trialData = SessionData.RawEvents.Trial{trialNum};
        
        % Get response window duration for this trial
        if isfield(SessionData, 'ResWin') && length(SessionData.ResWin) >= trialNum
            ResWin = SessionData.ResWin(trialNum);
        else
            ResWin = 1; % Default response window if not available
        end
        
        % Get stimulus start time
        if isfield(trialData, 'States') && isfield(trialData.States, 'Stimulus') && ~isempty(trialData.States.Stimulus)
            stimulusStart = trialData.States.Stimulus(1);
            responseWindowEnd = stimulusStart + ResWin;
        else
            continue; % Skip trials without stimulus state
        end
        
        % Check for left-side lick (BNC1High) in response window
        hasLeftLick = false;
        leftLickTimes = [];
        if isfield(trialData.Events, 'BNC1High') && ~isempty(trialData.Events.BNC1High)
            leftLickTimes = trialData.Events.BNC1High(trialData.Events.BNC1High >= stimulusStart & trialData.Events.BNC1High <= responseWindowEnd);
            hasLeftLick = ~isempty(leftLickTimes);
        end
        
        % Check for right-side lick (BNC2High) in response window
        hasRightLick = false;
        rightLickTimes = [];
        if isfield(trialData.Events, 'BNC2High') && ~isempty(trialData.Events.BNC2High)
            rightLickTimes = trialData.Events.BNC2High(trialData.Events.BNC2High >= stimulusStart & trialData.Events.BNC2High <= responseWindowEnd);
            hasRightLick = ~isempty(rightLickTimes);
        end

        % Initialize first response side
        firstResponseSide = NaN;
        % Determine the first response side if both sides are licked
        if hasLeftLick && hasRightLick
            % Both sides have licks, find which came first
            firstLeftLick = min(leftLickTimes);
            firstRightLick = min(rightLickTimes);
            if firstLeftLick <= firstRightLick
                firstResponseSide = 1;
            else
                firstResponseSide = 2;
            end
        elseif hasLeftLick
            firstResponseSide = 1;
        elseif hasRightLick
            firstResponseSide = 2;
        end
        % If neither side has lick, firstResponseSide remains NaN
        
        % Determine which condition this trial belongs to
        % Skip if no response
        if isnan(firstResponseSide)
            continue;
        end
        
        if isCatchTrial(trialNum)
            % Catch trial
            catchCondition(1) = catchCondition(1) + 1; % Total responses
            if firstResponseSide == 1
                catchCondition(2) = catchCondition(2) + 1; % Left responses
            else
                catchCondition(3) = catchCondition(3) + 1; % Right responses
            end
        else
            condition = conditionIndex(trialNum);
            if condition == 0
                continue;
            end
            
            conditions(condition, 1) = conditions(condition, 1) + 1;
            if firstResponseSide == 1
                conditions(condition, 2) = conditions(condition, 2) + 1;
            else
                conditions(condition, 3) = conditions(condition, 3) + 1;
            end
        end
    end
    
    % Calculate response rates for each condition
    % Count all trials in each condition, including trials without responses.
    nTrialsPerCondition = zeros(1, nConditions);
    for i = 1:nConditions
        nTrialsPerCondition(i) = sum(conditionIndex == i);
    end
    
    % Calculate response rates and proportions for each condition
    responseRates = zeros(1, nConditions);
    leftProps = zeros(1, nConditions);
    rightProps = zeros(1, nConditions);
    
    for i = 1:nConditions
        conditionData = conditions(i, :);
        
        if nTrialsPerCondition(i) > 0
            responseRates(i) = conditionData(1) / nTrialsPerCondition(i);
            if conditionData(1) > 0
                leftProps(i) = (conditionData(2) / conditionData(1)) * responseRates(i);
                rightProps(i) = (conditionData(3) / conditionData(1)) * responseRates(i);
            end
        end
    end
    
    % Calculate catch trial response rate
    catchTrials = find(isCatchTrial);
    nCatchTrials = length(catchTrials);
    if nCatchTrials > 0
        catchResponseRate = catchCondition(1) / nCatchTrials;
        if catchCondition(1) > 0
            catchLeftProp = (catchCondition(2) / catchCondition(1)) * catchResponseRate;
            catchRightProp = (catchCondition(3) / catchCondition(1)) * catchResponseRate;
        else
            catchLeftProp = 0;
            catchRightProp = 0;
        end
    else
        catchLeftProp = 0;
        catchRightProp = 0;
    end
        
    % Prepare data for stacked bar plot
    % Each row represents a condition, columns are: [left responses, right responses]
    barData = [leftProps', rightProps'];
    if nCatchTrials > 0
        barData = [barData; catchLeftProp, catchRightProp];
    end
    
    % Prepare labels for x-axis
    if nCatchTrials > 0
        xLabels{end+1} = 'Catch';
    end

    % Plot stacked bar chart
    axes(ax);
    cla(ax);
    if isempty(barData)
        warning('PlotBarResponse:NoValidConditions', 'No valid stimulus conditions found.');
        text(ax, 0.5, 0.5, 'No valid stimulus conditions', ...
            'HorizontalAlignment', 'center', 'FontSize', 14);
        return;
    end
    hold(ax, 'on');

    % MATLAB treats a single row as a vector instead of two bar series.
    if size(barData, 1) == 1
        b = bar(ax, [barData; 0 0], 'stacked');
        for i = 1:numel(b)
            b(i).YData = b(i).YData(1);
            b(i).XData = 1;
        end
    else
        b = bar(ax, barData, 'stacked');
    end
    b(1).FaceColor = [0.2 0.4 0.8];
    b(2).FaceColor = [0.8 0.2 0.2];

    nBars = size(barData, 1);
    ax.XTick = 1:nBars;
    ax.XTickLabel = xLabels;
    if nBars > 4
        xtickangle(ax, 45);
    else
        xtickangle(ax, 0);
    end
    xlabel(ax, 'Stimulus Condition');
    ylabel(ax, 'Response Rate');
    title(ax, 'Response Rate by Condition');
    ylim(ax, [0 1]);
    lgd = legend(ax, {'Left', 'Right'}, 'Location', 'eastoutside');
    lgd.Box = 'off'; lgd.Color = 'none';
    grid(ax, 'on');
    hold(ax, 'off');
    if customAxes || ~isempty(customPlotFig)
        drawnow;
    end
    if customAxes
        position = ax.Position;
        extraBottom = max(0, ax.TightInset(2) - position(2));
        extraBottom = min(extraBottom, position(4) / 2);
        if extraBottom > 0
            position(2) = position(2) + extraBottom;
            position(4) = position(4) - extraBottom;
            ax.Position = position;
            if ~isempty(customPlotFig)
                drawnow;
            end
        end
    end
end

function [conditionIndex, labels] = stimulusConditions(stimTable, isCatchTrial, groupBy)
        names = stimTable.Properties.VariableNames;
        vibNames = {'VibFreq', 'VibAmp', 'VibTypeName'};
        soundNames = {'AudIntensity', 'SndTypeName', 'ModFreq', 'ModDepth', ...
            'AudFreq', 'AudFreqMin', 'AudFreqMax', 'LogDensity', 'RiseTime', 'FallTime'};
        hasVibration = all(ismember(vibNames(1:2), names));
        hasSound = any(ismember(soundNames, names));
        if (strcmp(groupBy, 'vibration') && ~hasVibration) || ...
                (strcmp(groupBy, 'sound') && ~hasSound) || ...
                (~hasVibration && ~hasSound)
            error('PlotBarResponse:MissingStimulusColumns', ...
                'StimTable does not contain the columns needed for %s grouping.', groupBy);
        end
        useVibration = hasVibration && ~strcmp(groupBy, 'sound');
        useSound = hasSound && ~strcmp(groupBy, 'vibration');
        vibNames = vibNames(ismember(vibNames, names));
        soundNames = soundNames(ismember(soundNames, names));

        % Parameters of an absent modality do not describe the stimulus.
        normalized = stimTable;
        if useVibration
            noVibration = normalized.VibAmp == 0;
            normalized.VibFreq(noVibration) = 0;
            if ismember('VibTypeName', vibNames)
                normalized.VibTypeName = string(normalized.VibTypeName);
                normalized.VibTypeName(noVibration) = "";
            end
        end
        if useSound && ismember('AudIntensity', soundNames)
            noSound = normalized.AudIntensity == -Inf;
            for i = 1:numel(soundNames)
                name = soundNames{i};
                if strcmp(name, 'AudIntensity')
                    continue;
                end
                if strcmp(name, 'SndTypeName')
                    normalized.(name) = string(normalized.(name));
                    normalized.(name)(noSound) = "";
                else
                    normalized.(name)(noSound) = NaN;
                end
            end
        end

        selected = {};
        if useVibration
            selected = [selected, vibNames];
        end
        if useSound
            selected = [selected, soundNames];
        end
        valid = ~isCatchTrial;
        if useVibration
            valid = valid & ~isnan(normalized.VibFreq) & ~isnan(normalized.VibAmp);
        end
        if useSound && ismember('AudIntensity', soundNames)
            valid = valid & ~isnan(normalized.AudIntensity);
        end
        rows = find(valid);
        showVibType = false;
        if useVibration && ismember('VibTypeName', vibNames)
            vibrationRows = rows(normalized.VibAmp(rows) ~= 0);
            vibTypes = string(normalized.VibTypeName(vibrationRows));
            vibTypes = unique(vibTypes(~ismissing(vibTypes) & strlength(vibTypes) > 0));
            showVibType = numel(vibTypes) > 1;
        end
        groups = normalized(rows, selected);
        % MATLAB's unique treats NaNs as distinct; retain missingness separately.
        for i = 1:numel(selected)
            name = selected{i};
            value = groups.(name);
            if isnumeric(value) || islogical(value)
                missing = isnan(value);
                if any(missing)
                    value(missing) = 0;
                    groups.(name) = value;
                    groups.(['Missing_' name]) = missing;
                end
            else
                value = string(value);
                value(ismissing(value)) = "";
                groups.(name) = value;
            end
        end
        [~, representatives, groupIndex] = unique(groups, 'rows');
        conditionIndex = zeros(height(stimTable), 1);
        conditionIndex(rows) = groupIndex;
        showSound = true(1, numel(soundNames));
        varyingIntensity = false;
        if useSound && ismember('AudIntensity', soundNames)
            active = normalized.AudIntensity(rows) ~= -Inf;
            varyingIntensity = numel(unique(normalized.AudIntensity(rows(active)))) > 1;
            for j = 1:numel(soundNames)
                name = soundNames{j};
                if ~ismember(name, {'AudIntensity', 'SndTypeName', 'ModFreq', 'AudFreq'})
                    values = groups(active, name);
                    missingName = ['Missing_' name];
                    if ismember(missingName, groups.Properties.VariableNames)
                        values.(missingName) = groups.(missingName)(active);
                    end
                    showSound(j) = height(unique(values, 'rows')) > 1;
                end
            end
        end
        labels = cell(1, numel(representatives));
        for i = 1:numel(representatives)
            row = rows(representatives(i));
            parts = {};
            if useVibration
                vibLabel = [num2str(normalized.VibFreq(row), 4) ' Hz @ ' ...
                    num2str(normalized.VibAmp(row), 4)];
                if showVibType && strlength(string(normalized.VibTypeName(row))) > 0
                    vibLabel = [char(string(normalized.VibTypeName(row))) ' ' vibLabel];
                end
                parts{end+1} = ['Vib: ' vibLabel];
            end
            if useSound
                if ~ismember('AudIntensity', soundNames) || normalized.AudIntensity(row) ~= -Inf
                    soundParts = {};
                    isAM = ismember('SndTypeName', soundNames) && ...
                        strcmp(string(normalized.SndTypeName(row)), 'AM Noise');
                    if isAM
                        amLabel = 'AM';
                        if ismember('ModFreq', soundNames) && ~isnan(normalized.ModFreq(row))
                            amLabel = [amLabel ' ' num2str(normalized.ModFreq(row), 4)];
                        end
                        soundParts{end+1} = amLabel;
                    end
                    for j = 1:numel(soundNames)
                        if ~showSound(j)
                            continue;
                        end
                        name = soundNames{j};
                        if isAM && (ismember(name, {'SndTypeName', 'ModFreq'}) || ...
                                (strcmp(name, 'AudIntensity') && ~varyingIntensity))
                            continue;
                        end
                        value = normalized.(name);
                        if isnumeric(value) || islogical(value)
                            if ~isnan(value(row))
                                soundParts{end+1} = [name '=' num2str(value(row), 4)];
                            end
                        elseif ~ismissing(string(value(row))) && strlength(string(value(row))) > 0
                            soundParts{end+1} = [name '=' char(string(value(row)))];
                        end
                    end
                    if isAM
                        parts{end+1} = strjoin(soundParts, ', ');
                    else
                        parts{end+1} = ['Sound: ' strjoin(soundParts, ', ')];
                    end
                end
            end
            labels{i} = strjoin(parts, ' | ');
        end
end