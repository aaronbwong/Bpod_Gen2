function StimParams = CategorizationStimParamGui()
% Load a predefined CSV and collect session-wide Categorization settings.
[file, folder] = uigetfile('*.csv', 'Select the Categorization stimulus table');
if isequal(file, 0)
    error('Categorization:Cancelled', 'Stimulus table selection was cancelled.');
end
path = fullfile(folder, file);
options = detectImportOptions(path);
textColumns = intersect({'RewardSide', 'SndTypeName', 'VibTypeName'}, options.VariableNames);
options = setvartype(options, textColumns, 'string');
stimuli = ValidateCategorizationStimuli(readtable(path, options));

prompts = {'Number of trials', 'Stimulus duration (ms)', 'Ramp duration (ms)', ...
    'Minimum ITI (s)', 'Maximum ITI (s)', 'Minimum quiet time (s)', ...
    'Maximum quiet time (s)', 'Response window (s)', 'Reward amount (uL)'};
defaults = {'200', '1000', '10', '5', '10', '1', '2', '1', '6'};
answers = inputdlg(prompts, 'Categorization session settings', 1, defaults);
if isempty(answers)
    error('Categorization:Cancelled', 'Session settings were cancelled.');
end
values = cellfun(@str2double, answers);
if any(~isfinite(values)) || any(values < 0) || values(1) < 1 || ...
        values(1) ~= fix(values(1)) || values(2) <= 0 || round(192*values(3)) < 1 || ...
        2*values(3) > values(2) || values(5) < values(4) || values(7) < values(6) || ...
        values(8) <= 0 || values(9) <= 0
    error('Categorization:InvalidSettings', 'Invalid session settings; check the values and ranges.');
end
StimParams.Stimuli = stimuli;
StimParams.StimulusFile = path;
StimParams.Session.TypeName = 'Mixed';
StimParams.Duration = values(2);
StimParams.Ramp = values(3);
StimParams.Behave = struct('NumTrials', values(1), 'MinITI', values(4), ...
    'MaxITI', values(5), 'MinQuietTime', values(6), 'MaxQuietTime', values(7), ...
    'ResWin', values(8), 'RewardAmount', values(9));
end
