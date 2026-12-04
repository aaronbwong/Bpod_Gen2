% Categorization protocol
% This protocol is used to categorize the stimuli into different categories by frequency
% Stimuli will be played in a random order, and the animal will be rewarded for licking the correct spout
function Categorization()
    global BpodSystem

    figurePosition = [20 -230 1200 800];
    ParameterGUILocation = [840, 650];

    % Create trial manager object
    trialManager = BpodTrialManager;

    % Initialize HiFi module
    H = BpodHiFi('COM3');
    H.SamplingRate = 192000;

    % get parameters from StimParamGui
    StimParams = BpodSystem.ProtocolSettings.StimParams;
    Ramp = StimParams.Ramp;
    NumTrials = StimParams.Behave.NumTrials;
    StimDur = StimParams.Duration/1000;

    % Save Protocol name and Subject name to Data.Info
    BpodSystem.Data.Info.ProtocolName = BpodSystem.GUIData.ProtocolName;
    BpodSystem.Data.Info.SubjectName = BpodSystem.GUIData.SubjectName;
    
    % Generate complete randomized StimTable (includes CorrectSide and Rewarded columns)
    StimTable = GenStimSeq(StimParams);

    % Generate LeftRightSeq structure for data consistency (similar to AntiBias)
    LeftRightSeq = GenLeftRightSeq(StimParams);

    % Load calibration table
    CalFile = 'Calibration Files\CalTable_20250923.mat';
    load(CalFile,'CalTable');

    % Setup default parameters
    S = struct;
    % use the behavior parameters from StimParamGui as default values
    S.GUI.MinITI = StimParams.Behave.MinITI; % seconds
    S.GUI.MaxITI = StimParams.Behave.MaxITI; % seconds
    S.GUI.MinQuietTime = StimParams.Behave.MinQuietTime; % seconds
    S.GUI.MaxQuietTime = StimParams.Behave.MaxQuietTime; % seconds
    S.GUI.RewardAmount = StimParams.Behave.RewardAmount; % µL
    S.GUI.ResWin = StimParams.Behave.ResWin; % seconds
    S.GUI.CutOffPeriod = 60; % seconds

    % Initialize parameter GUI
    BpodParameterGUI('init', S);
    BpodSystem.ProtocolFigures.ParameterGUI.Position(1:2) = ParameterGUILocation;
    % Create update button
    uicontrol('Style', 'pushbutton', ...
        'String', 'Update Parameters', ...
        'Position', [250 260 150 30], ...  % [left bottom width height]
        'FontSize', 12, ...
        'Callback', @updateParams);

    % Initialize update flag
    updateFlag = false;

    % Update button callback function
    function updateParams(~, ~)
        updateFlag = true;
        disp('Parameters updated');
    end

    % Save the LeftRightSeq and StimParams to SessionData (similar to AntiBias)
    BpodSystem.Data.LeftRightSeq = LeftRightSeq;
    BpodSystem.Data.StimParams = StimParams;
    
    % Initialize StimTable as empty table (will be populated trial by trial, similar to AntiBias)
    BpodSystem.Data.StimTable = table();
    
    % Initialize data arrays
    BpodSystem.Data.CorrectSide = [];
    BpodSystem.Data.IsCorrect = [];
    BpodSystem.Data.IsCatchTrial = [];
    BpodSystem.Data.ITIBefore = [];
    BpodSystem.Data.ITIAfter = [];
    BpodSystem.Data.TimerDuration = [];
    BpodSystem.Data.ResWin = [];
    BpodSystem.Data.CutOff = [];
    
    %% Initialize plots
    % Initialize the outcome plot with different trial types for left/right spouts
    % trialTypes = ones(1, NumTrials); % Will be updated based on correctSide (1=left, 2=right, 3=boundary)
    % outcomePlot = LiveOutcomePlot([1 2], {'Left Spout', 'Right Spout'}, trialTypes, NumTrials); % Create an instance of the LiveOutcomePlot GUI
    % % Arg1 = trialTypeManifest, a list of possible trial types (1=left, 2=right).
    % % Arg2 = trialTypeNames, a list of names for each trial type in trialTypeManifest
    % % Arg3 = trialTypes, a list of integers denoting precomputed trial types in the session
    % % Arg4 = nTrialsToShow, the number of trials to show
    % outcomePlot.RewardStateNames = {'LeftReward', 'RightReward'}; % List of state names where reward was delivered
    % outcomePlot.CorrectStateNames = {'LeftReward', 'RightReward'}; % States where correct response was made
    
    %% Initialize custom figure with layout matching MainAn_v2 combined figure
    % Layout: 3 rows x 3 columns
    % Row 1: PlotLickIntervals, PlotResLatency, PlotLickRaster
    % Row 2: PlotSessionSummary, PlotCDFHitRate, PlotBarResponse
    % Row 3: PlotHitResponseRate (centered), empty, empty
    customPlotFig = figure('Name', 'Behavior Analysis', 'Position', figurePosition);
    
    % Subplot 1: Session Summary (1,1) - left column, spans 2 rows
    summaryAx = subplot(3, 3, [1,4]);
    axis(summaryAx, 'off');
    
    % Subplot 2: Lick Intervals (1,2) - middle column, row 2
    lickIntervalAx = subplot(3, 3, 5);
    title(lickIntervalAx, 'Lick Intervals Distribution');
    xlabel(lickIntervalAx, 'Lick Interval (seconds)');
    ylabel(lickIntervalAx, 'Count');
    grid(lickIntervalAx, 'on');
    hold(lickIntervalAx, 'on');
    
    % Subplot 3: Response Latency (1,3) - middle column, row 3
    resLatencyAx = subplot(3, 3, 6);
    title(resLatencyAx, 'Response Latency Distribution');
    xlabel(resLatencyAx, 'Response Latency (seconds)');
    ylabel(resLatencyAx, 'Count');
    grid(resLatencyAx, 'on');
    hold(resLatencyAx, 'on');
    
    % Subplot 4: Lick Raster (2,1) - top 2 rows, spans 2 columns (split into 2 subplots)
    rasterAx1 = subplot(3, 3, 2);
    title(rasterAx1, 'Licks aligned to stimulus onset (full range)');
    xlabel(rasterAx1, 'Time re stim. onset (s)');
    ylabel(rasterAx1, 'Trial number');
    grid(rasterAx1, 'on');
    hold(rasterAx1, 'on');
    
    rasterAx2 = subplot(3, 3, 3);
    title(rasterAx2, 'Licks aligned to stimulus onset (response window)');
    xlabel(rasterAx2, 'Time re stim. onset (s)');
    ylabel(rasterAx2, 'Trial number');
    grid(rasterAx2, 'on');
    hold(rasterAx2, 'on');
    
    % Subplot 5: CDF Hit Rate (2,2) - middle column, row 3
    cdfHitRateAx = subplot(3, 3, 8);
    title(cdfHitRateAx, 'CDF of Hit Rate');
    xlabel(cdfHitRateAx, 'Reaction Time (s)');
    ylabel(cdfHitRateAx, 'Cumulative Proportion');
    grid(cdfHitRateAx, 'on');
    hold(cdfHitRateAx, 'on');
    
    % Subplot 6: Bar Response (2,3) - right column, row 2
    barResponseAx = subplot(3, 3, 7);
    title(barResponseAx, 'Response Rate by Condition');
    xlabel(barResponseAx, 'Condition');
    ylabel(barResponseAx, 'Response Rate');
    grid(barResponseAx, 'on');
    hold(barResponseAx, 'on');
    
    % Subplot 7: Hit Response Rate (3,2) - right column, row 3
    responseRateAx = subplot(3, 3, 9);
    title(responseRateAx, 'Hit Rate and Response Rate');
    xlabel(responseRateAx, 'Trial number');
    ylabel(responseRateAx, 'Rate');
    grid(responseRateAx, 'on');
    hold(responseRateAx, 'on');
    
    % Adjust subplot spacing for better layout
    set(customPlotFig, 'Units', 'normalized');
    
    % Add overall title
    sgtitle(customPlotFig, ['Behavior Analysis: ' BpodSystem.GUIData.SubjectName], ...
        'FontSize', 14, 'FontWeight', 'bold', 'Interpreter', 'none');
    
    % Register figure with BpodSystem so it closes when protocol ends
    BpodSystem.ProtocolFigures.CustomPlotFig = customPlotFig;

    % Prepare and start first trial
    fprintf('=========== Trial %d ===========\n',1);
    [sma, S, updateFlag] = PrepareStateMachine(S, 1, updateFlag, StimTable, CalTable, H, Ramp);
    trialManager.startTrial(sma);

    % Main loop, runs once per trial
    for currentTrial = 1:NumTrials
        % Check if update button was pressed
        if updateFlag
            % Get parameters from GUI
            S = BpodParameterGUI('sync', S);
            updateFlag = false; % reset flag
        end
        
        % Save all trial parameters from S BEFORE preparing next trial
        BpodSystem.Data.IsCatchTrial(currentTrial) = S.IsCatchTrial;
        BpodSystem.Data.ITIBefore(currentTrial) = S.ITIBefore;
        BpodSystem.Data.ITIAfter(currentTrial) = S.ITIAfter;
        BpodSystem.Data.ThisITI(currentTrial) = S.ThisITI;
        BpodSystem.Data.QuietTime(currentTrial) = S.QuietTime;
        BpodSystem.Data.TimerDuration(currentTrial) = S.TimerDuration;
        BpodSystem.Data.RewardAmount(currentTrial) = S.RewardAmount;
        BpodSystem.Data.ResWin(currentTrial) = S.ResWin;
        BpodSystem.Data.CutOff(currentTrial) = S.CutOff;
        BpodSystem.Data.CorrectSide(currentTrial) = S.CorrectSide;
        BpodSystem.Data.TrialSettings(currentTrial) = S;

        % Add current trial's stimRow to StimTable (similar to AntiBias)
        currentStimRow = StimTable(currentTrial, :);
        if ~isempty(currentStimRow)
            if height(BpodSystem.Data.StimTable) == 0
                % First trial - create table
                BpodSystem.Data.StimTable = currentStimRow;
            else
                % Append to existing table
                BpodSystem.Data.StimTable = [BpodSystem.Data.StimTable; currentStimRow];
            end
        end

        % % Wait for trigger states (LeftReward, RightReward, WaitToFinish)
        currentTrialEvents = trialManager.getCurrentEvents({'LeftReward', 'RightReward', 'WaitToFinish'});
        if BpodSystem.Status.BeingUsed == 0; return; end % If user hit console "stop" button, end session

        % Check trial outcome from the captured events
        isCorrect = false;
        if BpodSystem.Data.IsCatchTrial(currentTrial)
            isCorrect = true; % Catch trials are excluded from response scoring
            disp(['Trial ' num2str(currentTrial) ': Catch trial - no response expected.']);
        elseif ismember({'Condition6'}, currentTrialEvents.EventsCaptured)
            disp(['Trial ' num2str(currentTrial) ': Manually rewarded']);
        elseif any(ismember({'LeftReward', 'RightReward'}, currentTrialEvents.StatesVisited))
            isCorrect = true;
            disp(['Trial ' num2str(currentTrial) ': Correct response!']);
        else
            disp(['Trial ' num2str(currentTrial) ': Miss or incorrect response.']);
        end
        BpodSystem.Data.IsCorrect(currentTrial) = isCorrect;

        % Preparing next trial's state machine
        if currentTrial < NumTrials            
            fprintf('=========== Trial %d ===========\n',currentTrial+1);
            % Prepare next trial's state machine
            [sma, S, updateFlag] = PrepareStateMachine(S, currentTrial+1, updateFlag, StimTable, CalTable, H, Ramp);
            
            SendStateMachine(sma, 'RunASAP'); % Send next trial's state machine during current trial
        end

        % Get trial data
        RawEvents = trialManager.getTrialData;
        if BpodSystem.Status.BeingUsed == 0; return; end % If user hit console "stop" button, end session
        
        % Handle pause condition
        HandlePauseCondition;
        
        % Start next trial if not the last one
        if currentTrial < NumTrials
            trialManager.startTrial(); % Start processing the next trial's events
        end

        % Process trial data if available
        if ~isempty(fieldnames(RawEvents))
            BpodSystem.Data = AddTrialEvents(BpodSystem.Data, RawEvents);
            
            % Save trial timestamp
            BpodSystem.Data.TrialStartTimestamp(currentTrial) = RawEvents.TrialStartTimestamp;
            
            % Update all plots with layout matching MainAn_v2 combined figure
            try
                PlotSessionSummary(BpodSystem.Data, 'FigureHandle', customPlotFig, 'Axes', summaryAx);
                PlotLickIntervals(BpodSystem.Data, 'FigureHandle', customPlotFig, 'Axes', lickIntervalAx);
                PlotResLatency(BpodSystem.Data, 'FigureHandle', customPlotFig, 'Axes', resLatencyAx);
                PlotLickRaster(BpodSystem.Data, 'FigureHandle', customPlotFig, 'Axes', {rasterAx1, rasterAx2});
                PlotCDFHitRate(BpodSystem.Data, 'FigureHandle', customPlotFig, 'Axes', cdfHitRateAx);
                PlotBarResponse(BpodSystem.Data, 'FigureHandle', customPlotFig, 'Axes', barResponseAx);
                PlotHitResponseRate(BpodSystem.Data, 'FigureHandle', customPlotFig, 'Axes', responseRateAx);
            catch ME
                % Silent error handling - don't let plot errors interrupt the protocol
                disp(['Plot update error: ' ME.message]);
            end

            SaveBpodSessionData;
        end

        HandlePauseCondition;
        if BpodSystem.Status.BeingUsed == 0
            return
        end
    end

    % Nested helpers
    function [sma, S, updateFlag] = PrepareStateMachine(S, currentTrial, updateFlag, StimTable, CalTable, H, Ramp)
        if updateFlag
            S = BpodParameterGUI('sync', S);
            updateFlag = false;
        end

        % Get current stimulus row from StimTable
        currentStimRow = StimTable(currentTrial, :);
        
        % Generate sound&vibration waveform
        soundWave = GenStimWave(currentStimRow, CalTable);
        soundWave = ApplySinRamp(soundWave, Ramp, H.SamplingRate);
        
        % Display trial info with configuration
        for k = 1:2
            fprintf('%s: %g\t', currentStimRow.Properties.VariableNames{k}, currentStimRow{1,k});
        end
        fprintf('\n');
        
        % Load the sound wave into BpodHiFi
        % Alternate between two HiFi buffers so loading the next trial never overwrites a sound still playing
        playSlot = 1 + mod(currentTrial - 1, 2);
        H.load(playSlot, soundWave);
        H.push();

        % Generate random ITI and quiet time for this trial
        ITIBefore = S.GUI.MinITI/2;
        ITIAfter = S.GUI.MinITI/2 + rand() * (S.GUI.MaxITI - S.GUI.MinITI);
        ThisITI = ITIBefore + ITIAfter;
        QuietTime = S.GUI.MinQuietTime + rand() * (S.GUI.MaxQuietTime - S.GUI.MinQuietTime);
        TimerDuration = ITIAfter + StimDur; % GlobalTimer2 covers stimulus + ITI after
        RewardAmount = S.GUI.RewardAmount;
        ResWin = S.GUI.ResWin;
        CutOff = S.GUI.CutOffPeriod;

        % Get valve times
        ValveTimes = BpodLiquidCalibration('GetValveTimes', RewardAmount, [1 2]);
        LeftValveTime = ValveTimes(1);
        RightValveTime = ValveTimes(2);
        
        % Determine trial conditions from StimTable
        correctSide = StimTable.CorrectSide(currentTrial);
        isCatchTrial = (StimTable.VibFreq(currentTrial) == 0);
        
        % Store trial parameters in S for later use (similar to AntiBias)
        S.ITIBefore = ITIBefore;
        S.ITIAfter = ITIAfter;
        S.ThisITI = ThisITI;
        S.QuietTime = QuietTime;
        S.TimerDuration = TimerDuration;
        S.RewardAmount = RewardAmount;
        S.LeftValveTime = LeftValveTime;
        S.RightValveTime = RightValveTime;
        S.ResWin = ResWin;
        S.CutOff = CutOff;
        S.CorrectSide = correctSide;
        S.IsCatchTrial = isCatchTrial;

        if correctSide == 1
            correctResponse = 'left';
        elseif correctSide == 2
            correctResponse = 'right';
        elseif correctSide == 3
            correctResponse = 'boundary'; % Special case for boundary frequency
        else
            correctResponse = 'left'; % Default fallback
        end

        if isCatchTrial
            disp('Catch trial');
        end

        % Create state machine
        sma = NewStateMachine();
  
        % Set condition for BNC1 and BNC2 states
        sma = SetCondition(sma, 1, 'BNC1', 0); % Condition 1: BNC1 is HIGH (licking detected)
        sma = SetCondition(sma, 2, 'BNC1', 1); % Condition 2: BNC1 is LOW (no licking detected)
        sma = SetCondition(sma, 3, 'BNC2', 0); % Condition 3: BNC2 is HIGH (licking detected)
        sma = SetCondition(sma, 4, 'BNC2', 1); % Condition 4: BNC2 is LOW (no licking detected)
        

        % Set timer and condition for the cut-off period if animal is
        % licking continuously and stuck with prolongation of ITI
        sma = SetGlobalTimer(sma, 'TimerID', 1, 'Duration', CutOff);
        sma = SetCondition(sma, 5, 'GlobalTimer1', 0); % Condition 5: GlobalTimer1 has ended

        % Set Condition for Port1In as manual Switch for reward given together with stimulus
        sma = SetCondition(sma, 6, 'Port1', 0);
        
        % Add states
        % Ready state under different conditions
        if ITIBefore-QuietTime > 0
            sma = AddState(sma, 'Name', 'Ready', ...
                'Timer', ITIBefore-QuietTime, ...
                'StateChangeConditions', {'Tup', 'NoLick'}, ...
                'OutputActions', {'GlobalTimerTrig', 1});
            sma = AddState(sma, 'Name', 'NoLick', ...
                'Timer', QuietTime, ...
                'StateChangeConditions', {'Condition1', 'ResetNoLick1','Condition3', 'ResetNoLick2', 'Tup', 'Stimulus','Condition5', 'Stimulus'}, ...
                'OutputActions', {});
            sma = AddState(sma, 'Name', 'ResetNoLick1', ...
                'Timer', 0, ...
                'StateChangeConditions', {'Condition2', 'NoLick','Condition5', 'Stimulus'}, ...
                'OutputActions', {});
            sma = AddState(sma, 'Name', 'ResetNoLick2', ...
                'Timer', 0, ...
                'StateChangeConditions', {'Condition4', 'NoLick','Condition5', 'Stimulus'}, ...
                'OutputActions', {});
        else
            sma = AddState(sma, 'Name', 'Ready', ...
                'Timer', ITIBefore, ...
                'StateChangeConditions', {'Condition1', 'ResetNoLick1','Condition3', 'ResetNoLick2','Tup', 'Stimulus'}, ...
                'OutputActions', {'GlobalTimerTrig', 1});
            sma = AddState(sma, 'Name', 'NoLick', ...
                'Timer', QuietTime, ...
                'StateChangeConditions', {'Condition1', 'ResetNoLick1', 'Condition3', 'ResetNoLick2','Tup', 'Stimulus'}, ...
                'OutputActions', {});
            sma = AddState(sma, 'Name', 'ResetNoLick1', ...
                'Timer', 0, ...
                'StateChangeConditions', {'Condition2', 'NoLick','Condition5', 'Stimulus'}, ...
                'OutputActions', {});
            sma = AddState(sma, 'Name', 'ResetNoLick2', ...
                'Timer', 0, ...
                'StateChangeConditions', {'Condition4', 'NoLick','Condition5', 'Stimulus'}, ...
                'OutputActions', {});
        end

        % The timer begins at the stimulus state, the duration is Stimulus+ITI
        sma = SetGlobalTimer(sma, 'TimerID', 2, 'Duration', TimerDuration); 

        % Stimulus state - plays stimulus until animal licks correct side
        if isCatchTrial
            % Catch trial - no response expected, just play stimulus for fixed duration
            sma = AddState(sma, 'Name', 'Stimulus', ...
                'Timer', ResWin, ... % "Response window"
                'StateChangeConditions', {'Tup', 'WaitToFinish'}, ...
                                'OutputActions', {'HiFi1', ['P' playSlot-1],'GlobalTimerTrig', 2});
        else
            % Regular trial - stimulus plays until correct lick
            if strcmp(correctResponse, 'left')
                % Left is correct - only respond to left lick (BNC1High)
                sma = AddState(sma, 'Name', 'Stimulus', ...
                    'Timer', ResWin, ... % Response window
                    'StateChangeConditions', {'BNC1High', 'LeftReward', 'BNC2High', 'WaitToFinish', 'Tup', 'WaitToFinish','Condition6', 'LeftReward'}, ...
                                        'OutputActions', {'HiFi1', ['P' playSlot-1],'GlobalTimerTrig', 2});
            elseif strcmp(correctResponse, 'right')
                % Right is correct - only respond to right lick (BNC2High)
                sma = AddState(sma, 'Name', 'Stimulus', ...
                    'Timer', ResWin, ... 
                    'StateChangeConditions', {'BNC1High', 'WaitToFinish', 'BNC2High', 'RightReward', 'Tup', 'WaitToFinish','Condition6', 'RightReward'}, ...
                                        'OutputActions', {'HiFi1', ['P' playSlot-1],'GlobalTimerTrig', 2});
            elseif strcmp(correctResponse, 'boundary')
                % Boundary frequency - both sides are correct
                sma = AddState(sma, 'Name', 'Stimulus', ...
                    'Timer', ResWin, ... 
                    'StateChangeConditions', {'BNC1High', 'LeftReward', 'BNC2High', 'RightReward', 'Tup', 'WaitToFinish'}, ...
                                        'OutputActions', {'HiFi1', ['P' playSlot-1],'GlobalTimerTrig', 2});
            end
        end
        
        % Left reward state - always reward for correct left lick
        sma = AddState(sma, 'Name', 'LeftReward', ...
            'Timer', LeftValveTime, ...
            'StateChangeConditions', {'Tup', 'WaitToFinish'}, ...
            'OutputActions', {'ValveState', 1}); % Valve 1 for left port
        
        % Right reward state - always reward for correct right lick
        sma = AddState(sma, 'Name', 'RightReward', ...
            'Timer', RightValveTime, ...
            'StateChangeConditions', {'Tup', 'WaitToFinish'}, ...
            'OutputActions', {'ValveState', 2}); % Valve 2 for right port

        % Set condition to check if GlobalTimer2 has ended
        sma = SetCondition(sma, 7, 'GlobalTimer2', 0); % Condition 7: GlobalTimer2 has ended
        
        % Checking state
        sma = AddState(sma, 'Name', 'WaitToFinish', ...
            'Timer', 0, ...  
            'StateChangeConditions', {'Condition7', 'exit'}, ...
            'OutputActions', {});
    end

end