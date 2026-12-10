function runEarlierPair(results, failed)
%runEarlierPair Run the cross-release pair with an earlier release, and say
%what kind of failure it was.
%   runEarlierPair(RESULTS, FAILED) runs tCrossRelease's
%   shareAWorkerWithAnEarlierRelease (MW_MCP_XV_RELEASES names the release)
%   from the current folder, writing JUnit XML to RESULTS. It fails the
%   step with a message that tells a selection that found the wrong number
%   of tests, a setup error (the pair errored before it could compare, such
%   as the release not building) and a real failure apart. FAILED is the
%   message for the last, which differs by job: on the source tree the
%   pair is expected to fail; on the renamed copy it must pass.

% Copyright 2026 The MathWorks, Inc.

    arguments
        results (1,1) string
        failed (1,1) string
    end
    folder = fileparts(results);
    if folder ~= "" && ~isfolder(folder)
        mkdir(folder);
    end
    s = matlab.unittest.TestSuite.fromFile("Test/integration/multiversion/tCrossRelease.m", ...
        ProcedureName="shareAWorkerWithAnEarlierRelease");
    runner = matlab.unittest.TestRunner.withTextOutput;
    runner.addPlugin(matlab.unittest.plugins.XMLPlugin.producingJUnitFormat(results));
    r = runner.run(s);
    disp(table(r));
    assert(isscalar(r), "Expected one test, the pair with the earlier release; " + ...
        "the selection found %d.", numel(r));
    assert(~r.Incomplete, "The pair with the earlier release errored before it " + ...
        "could compare: a setup error, not a clash.");
    assert(~r.Failed, "%s", failed);
end
