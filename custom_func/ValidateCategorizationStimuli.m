function stimuli = ValidateCategorizationStimuli(stimuli)
% Validate the predefined stimulus table and normalize its text columns.

required = {'Proportion', 'RewardSide', 'RewardProbability', 'IsCatchTrial', ...
    'AudIntensity', 'VibAmp', 'VibFreq', 'SndTypeName', 'VibTypeName'};
if ~istable(stimuli) || height(stimuli) == 0
    error('Categorization:InvalidStimuli', 'Stimuli must be a nonempty table.');
end
missing = setdiff(required, stimuli.Properties.VariableNames);
if ~isempty(missing)
    error('Categorization:InvalidStimuli', 'Missing stimulus columns: %s', strjoin(missing, ', '));
end
reserved = intersect({'CorrectSide', 'Rewarded', 'MMType', 'Duration', 'RampDur'}, ...
    stimuli.Properties.VariableNames);
if ~isempty(reserved)
    error('Categorization:InvalidStimuli', 'Generated columns cannot be supplied: %s', strjoin(reserved, ', '));
end

numericColumns = {'Proportion', 'RewardProbability', 'IsCatchTrial', 'AudIntensity', 'VibAmp', 'VibFreq'};
for i = 1:numel(numericColumns)
    value = stimuli.(numericColumns{i});
    if ~(isnumeric(value) || islogical(value)) || ~isreal(value) || ~isequal(size(value), [height(stimuli), 1])
        error('Categorization:InvalidStimuli', '%s must contain one numeric value per row.', numericColumns{i});
    end
end
weights = stimuli.Proportion;
if any(~isfinite(weights) | weights < 0 | weights ~= fix(weights)) || sum(weights) == 0
    error('Categorization:InvalidStimuli', 'Proportion must contain nonnegative whole numbers with a positive sum.');
end
if any(~isfinite(stimuli.RewardProbability) | stimuli.RewardProbability < 0 | stimuli.RewardProbability > 1)
    error('Categorization:InvalidStimuli', 'RewardProbability must be between 0 and 1.');
end
if any(~ismember(stimuli.IsCatchTrial, [0 1]))
    error('Categorization:InvalidStimuli', 'IsCatchTrial must contain 0 or 1.');
end
if any(isnan(stimuli.AudIntensity) | stimuli.AudIntensity == inf) || ...
        any(~isfinite(stimuli.VibAmp) | stimuli.VibAmp < 0 | stimuli.VibAmp > 1) || ...
        any(~isfinite(stimuli.VibFreq) | stimuli.VibFreq < 0)
    error('Categorization:InvalidStimuli', 'Use -Inf for silent sound, vibration amplitude from 0 to 1, and nonnegative finite frequency.');
end

textColumns = {'RewardSide', 'SndTypeName', 'VibTypeName'};
for i = 1:numel(textColumns)
    name = textColumns{i};
    value = stimuli.(name);
    if ~(iscellstr(value) || isstring(value) || iscategorical(value)) || numel(value) ~= height(stimuli)
        error('Categorization:InvalidStimuli', '%s must contain one text value per row.', name);
    end
    stimuli.(name) = cellstr(strtrim(string(value(:))));
end
stimuli.RewardSide = cellstr(lower(string(stimuli.RewardSide)));
if any(~ismember(stimuli.RewardSide, {'left', 'right', 'none', 'both', 'rand'}))
    error('Categorization:InvalidStimuli', 'RewardSide must be left, right, none, both, or rand.');
end

for i = 1:height(stimuli)
    if stimuli.AudIntensity(i) ~= -inf
        switch stimuli.SndTypeName{i}
            case 'Noise Burst'
                validateColumns(stimuli, i, {'AudFreqMin', 'AudFreqMax', 'LogDensity'});
                validateNoise(stimuli, i);
            case 'AM Noise'
                validateColumns(stimuli, i, {'ModFreq', 'ModDepth'});
                validateNoise(stimuli, i);
                if stimuli.ModFreq(i) < 0 || stimuli.ModDepth(i) < 0 || stimuli.ModDepth(i) > 1 
                    error('Categorization:InvalidStimuli', 'Invalid AM noise parameters in row %d.', i);
                end
            case 'Pure Tone'
                validateColumns(stimuli, i, {'AudFreq', 'RiseTime', 'FallTime'});
                if stimuli.AudFreq(i) <= 0 || stimuli.AudFreq(i) >= 96000 || ...
                        stimuli.RiseTime(i) < 0 || stimuli.FallTime(i) < 0
                    error('Categorization:InvalidStimuli', 'Invalid pure tone parameters in row %d.', i);
                end
            otherwise
                error('Categorization:InvalidStimuli', 'Unsupported sound type in row %d.', i);
        end
    end
    if stimuli.VibAmp(i) > 0
        if ~ismember(stimuli.VibTypeName{i}, {'Square', 'UniSine', 'BiSine'})
            error('Categorization:InvalidStimuli', 'Unsupported vibration type in row %d.', i);
        end
        if ~strcmp(stimuli.VibTypeName{i}, 'Square') && stimuli.VibFreq(i) <= 0
            error('Categorization:InvalidStimuli', 'Sine vibration requires a positive frequency in row %d.', i);
        end
    end
end
end

function validateColumns(stimuli, row, names)
for i = 1:numel(names)
    name = names{i};
    if ~ismember(name, stimuli.Properties.VariableNames)
        error('Categorization:InvalidStimuli', 'Missing column %s required for row %d.', name, row);
    end
    value = stimuli.(name);
    if ~isnumeric(value) || ~isreal(value) || ~isequal(size(value), [height(stimuli), 1]) || ...
            isnan(value(row)) || (~strcmp(name, 'TransTime') && ~isfinite(value(row)))
        error('Categorization:InvalidStimuli', '%s has an invalid numeric value in row %d.', name, row);
    end
end
end

function validateNoise(stimuli, row)
if stimuli.AudFreqMin(row) <= 0 || stimuli.AudFreqMax(row) <= stimuli.AudFreqMin(row) || ...
        stimuli.AudFreqMax(row) >= 96000 || ~ismember(stimuli.LogDensity(row), [0 1])
    error('Categorization:InvalidStimuli', 'Invalid noise frequency range or LogDensity in row %d.', row);
end
end
