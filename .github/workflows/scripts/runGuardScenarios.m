function runGuardScenarios(results)
%runGuardScenarios Run the worker guard's cross-release scenarios, S5 and
%S4b, on the source tree.
%   runGuardScenarios(RESULTS) runs tCrossRelease's
%   twoDevelopmentBuildsAreRefused (S5) and anUpgradeInAWarmWorkerIsRefused
%   (S4b) from the current folder, a plain-named checkout, writing JUnit
%   XML to RESULTS. Both need two development builds, so they run only on
%   a source tree; a renamed copy skips them.
%
%   The guard depends on how MCOS shares a class's Constant values between
%   archives in a worker, which may differ between MATLAB releases. CI's
%   main jobs run them on the sandbox's MATLAB; the MATLAB releases
%   workflow runs them on each release it installs.
%
%   It fails the step if the selection doesn't find exactly the two tests,
%   if either didn't run to the end (an assumption skipped it, or setup
%   failed), or if either failed.

% Copyright 2026 The MathWorks, Inc.

    arguments
        results (1,1) string
    end
    names = ["twoDevelopmentBuildsAreRefused", "anUpgradeInAWarmWorkerIsRefused"];
    folder = fileparts(results);
    if folder ~= "" && ~isfolder(folder)
        mkdir(folder);
    end
    s = matlab.unittest.TestSuite.fromFile("Test/integration/multiversion/tCrossRelease.m", ...
        ProcedureName=names);
    runner = matlab.unittest.TestRunner.withTextOutput;
    runner.addPlugin(matlab.unittest.plugins.XMLPlugin.producingJUnitFormat(results));
    r = runner.run(s);
    disp(table(r));
    assert(numel(r) == numel(names), "Expected %d tests, S5 and S4b; the " + ...
        "selection found %d.", numel(names), numel(r));
    assert(~any([r.Incomplete]), "S5 or S4b didn't run to the end: skipped " + ...
        "(is this a renamed copy?) or a setup error. See the output above.");
    assert(~any([r.Failed]), "The worker guard's scenarios failed on this " + ...
        "MATLAB release. See the output above.");
end
