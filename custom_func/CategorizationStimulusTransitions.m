function transitions = CategorizationStimulusTransitions(correctSide, rewarded)
% Correct but unrewarded licks use distinct states; manual reward remains available.
if rewarded
    leftState = 'LeftReward';
    rightState = 'RightReward';
else
    leftState = 'LeftCorrectNoReward';
    rightState = 'RightCorrectNoReward';
end
switch correctSide
    case 0 % none
        transitions = {'BNC1High', 'FalseAlarm', 'BNC2High', 'FalseAlarm', ...
            'Tup', 'WaitToFinish'};
    case 1 % left
        transitions = {'BNC1High', leftState, 'BNC2High', 'WrongResponse', ...
            'Tup', 'WaitToFinish', 'Condition6', 'LeftReward'};
    case 2 % right
        transitions = {'BNC1High', 'WrongResponse', 'BNC2High', rightState, ...
            'Tup', 'WaitToFinish', 'Condition6', 'RightReward'};
    case 3 % both
        transitions = {'BNC1High', leftState, 'BNC2High', rightState, 'Tup', 'WaitToFinish'};
    otherwise
        error('Categorization:InvalidSide', 'Invalid correct side: %g.', correctSide);
end
end
