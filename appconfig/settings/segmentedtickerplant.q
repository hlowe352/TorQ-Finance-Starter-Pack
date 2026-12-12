\d .

createlogs:1b;                  // create a logs

\d .stplg

multilog:`periodic;             // [tabperiod|singular|periodic|tabular|custom]: periodic logs every table to one file, in arrival order, so a replay of it is the exact live sequence
multilogperiod:0D01;
errmode:1b;
batchmode:`immediate;           // [memorybatch|defaultbatch|immediate]: immediate publishes each message as it arrives, so subscribers see the logged order
customcsv:hsym first .proc.getconfigfile["stpcustom.csv"];
replayperiod:`day               // [period|day|prior]

\d .proc

loadprocesscode:1b;

\d .eodtime

datatimezone:`$"GMT";
rolltimezone:`$"GMT";
