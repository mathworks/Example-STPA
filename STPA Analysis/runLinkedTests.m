function allPassed = runLinkedTests(tableRow)
    arguments
        tableRow safetyAnalysisMgr.SpreadsheetRow
    end
    
    outGoingLinks = getLinks(tableRow).outLinks;

    allPassed = true;

    for i = 1:numel(outGoingLinks)
        destination = outGoingLinks(i).destination;

        if destination.domain == "linktype_rmi_testmgr"
            testCase = slreq.structToObj(destination);
            result = run(testCase);
            allPassed = allPassed && result.Outcome == "Passed";
        end
    end

    if allPassed
        addFlag(tableRow,"check","Description","All tests passed...");
    else
        addFlag(tableRow, "check", "Description", "One or more tests failed!");
    end
end