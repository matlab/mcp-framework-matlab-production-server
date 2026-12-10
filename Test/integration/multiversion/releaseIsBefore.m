function tf = releaseIsBefore(tag, release)
%releaseIsBefore Is the release tag TAG earlier than RELEASE?
%   TF = releaseIsBefore(TAG, RELEASE) compares a tag such as "v1.6.0" with
%   a release such as "1.7.1", number by number. A tag that isn't a
%   three-part release version ("main", "v1.7") counts as not earlier, so
%   rules for earlier releases don't apply to it by accident.

% Copyright 2026 The MathWorks, Inc.

    arguments
        tag (1,1) string
        release (1,1) string
    end
    tf = false;
    v = versionParts(erase(tag, textBoundary("start") + "v"));
    r = versionParts(release);
    if isempty(v) || isempty(r)
        return
    end
    d = find(v ~= r, 1);
    tf = ~isempty(d) && v(d) < r(d);
end

function n = versionParts(text)
    n = [];
    if matches(text, digitsPattern + "." + digitsPattern + "." + digitsPattern)
        n = double(split(text, "."))';
    end
end
