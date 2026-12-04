function StimTable = GenStimSeqFromTable(StimParams)
% Generate independent shuffled blocks from the predefined stimulus counts.
stimuli = ValidateCategorizationStimuli(StimParams.Stimuli);
nTrials = StimParams.Behave.NumTrials;
if ~isnumeric(nTrials) || ~isscalar(nTrials) || ~isfinite(nTrials) || nTrials < 1 || nTrials ~= fix(nTrials)
    error('Categorization:InvalidSettings', 'NumTrials must be a positive whole number.');
end
if ~isnumeric(StimParams.Duration) || ~isscalar(StimParams.Duration) || ...
        ~isfinite(StimParams.Duration) || StimParams.Duration <= 0 || ...
        ~isnumeric(StimParams.Ramp) || ~isscalar(StimParams.Ramp) || ...
        ~isfinite(StimParams.Ramp) || round(192*StimParams.Ramp) < 1 || ...
        2*StimParams.Ramp > StimParams.Duration
    error('Categorization:InvalidSettings', 'Duration and Ramp must be positive milliseconds, with two ramps fitting in the duration.');
end

usesSoundEnvelope = stimuli.AudIntensity ~= -inf & ...
    ismember(stimuli.SndTypeName, {'AM Noise', 'Pure Tone'});
if any(usesSoundEnvelope)
    rampSamples = round(192 * StimParams.Ramp);
    if any(2*rampSamples > round(192*StimParams.Duration))
        error('Categorization:InvalidSettings', 'Sound rise and fall times must fit within the stimulus duration.');
    end
end

block = repelem((1:height(stimuli))', stimuli.Proportion);
blockSize = numel(block);
indices = zeros(nTrials, 1);
for start = 1:blockSize:nTrials
    count = min(blockSize, nTrials - start + 1);
    permutation = randperm(blockSize);
    indices(start:start+count-1) = block(permutation(1:count));
end
StimTable = stimuli(indices, :);
side = StimTable.RewardSide;
StimTable.CorrectSide = zeros(nTrials, 1);
StimTable.CorrectSide(strcmp(side, 'left')) = 1;
StimTable.CorrectSide(strcmp(side, 'right')) = 2;
StimTable.CorrectSide(strcmp(side, 'both')) = 3;
randomSide = strcmp(side, 'rand');
StimTable.CorrectSide(randomSide) = randi(2, sum(randomSide), 1);
StimTable.Rewarded = double(rand(nTrials, 1) < StimTable.RewardProbability & StimTable.CorrectSide ~= 0);

hasSound = StimTable.AudIntensity ~= -inf;
hasVibration = StimTable.VibAmp > 0;
StimTable.MMType = repmat({'OO'}, nTrials, 1);
StimTable.MMType(hasSound & ~hasVibration) = {'OA'};
StimTable.MMType(~hasSound & hasVibration) = {'SO'};
StimTable.MMType(hasSound & hasVibration) = {'SA'};
StimTable.Duration = repmat(StimParams.Duration, nTrials, 1);
StimTable.RampDur = repmat(StimParams.Ramp, nTrials, 1);
end
