# Leveraging Simulation and Automation for STPA

How do you know if your system is safe and capable of completing its intended purpose? This is the kind of question addressed via systematic safety analysis and mission engineering.
Engineering teams have been using various methodologies to analyze system safety and robustness for decades. Failure Mode and Effects Analysis (FMEA) is a common framework which measures the impact of component failures. But FMEA has an Achilles' heel: it doesn't account for how component interaction can lead to hazards. What if each component in a system is behaving as designed, but an accident still occurs? This is where frameworks like System-Theoretic Process Analysis (STPA) can help.

In this example, we will use STPA to analyze the robustness of a helicopter flight control system.

The example will focus on a new "Level Cruise Mode" algorithm.

This example uses the following MathWorks products:

- MATLAB&reg;
- Simulink&reg;
- Stateflow&trade;
- System Composer&trade;
- Requirements Toolbox&trade;
- Simulink Fault Analyzer&trade;
- Aerospace Blockset&trade;



## Getting Started
1. Clone this repo.
2. In MATLAB Command Window: `openProject("HelicopterSTPA.prj")`



*Copyright 2025 The MathWorks, Inc.*