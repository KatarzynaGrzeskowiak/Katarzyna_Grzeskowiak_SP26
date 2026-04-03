# Task: designing a Logical Data Model on assigned topic

This assignment evaluates your ability to analyze a domain and construct a consistent relational model. Reproduced schemas without justification will not be accepted. Your documentation must reflect independent reasoning.

## What should be done

Your task is to design a logical data model for one of the specified subject areas, which is assigned to you, based on the requirements for a database

- The model should be in 3rd normal form (3NF).
- Your model should include up to 10-15 tables (relations) - depending on domain complexity.
- Your model should include at least one many-to-many relationship (think about how to implement this relationship).
- The correct data types should be specified (logical PostgreSQL types).
- Keys (PK, FK) and other constraints (NOT NULL, UNIQUE, DEFAULT etc where appropriate) should be specified for all tables.
- The names of the tables and columns should be clear (adhere to the coding standards).
- All entities, relationships, cardinalities should be graphically indicated on the diagram. 
- The database must preserve historical information. Overwriting previous facts is not allowed.
- Сheck that the visualization of relationship matches the logic (no redundant data, relationships reflect business rules, attributes belong to the correct entities).
-   * [optional - for bonus consideration] include one advanced feature, such as a self-referential relationship or a composite key


We've randomly selected a topic for you to model and you can not change it.

You can find the topic chosen for you in the MS Teams Group -> General  -> Files: 'DB Basics file. Topic-Mentee.xlsx'
My is Politicial Campaign


Below you will find a detailed description of the topics you can focus on:

### Political Campaign Management

An independent commission collects data on election campaigns, voters, candidates, and political parties. Candidates may run independently or represent a party. Campaigns organize events such as rallies, meetings, and volunteer activities, and record donations with amounts and dates. They also track expenses, media interactions, public feedback, and survey results linked to specific regions and time periods.

The database should support analysis of campaign effectiveness, donor activity, event participation, and election outcomes. Historical changes in affiliations, roles, or results must be preserved, and the system should enable comparison across periods without duplicating descriptive data.

### Zarządzanie kampanią polityczną - Translation to polish

Niezależna komisja gromadzi dane dotyczące kampanii wyborczych, wyborców, kandydatów i partii politycznych. Kandydaci mogą kandydować niezależnie lub reprezentować partię. Kampanie organizują wydarzenia takie jak wiece, spotkania i działania wolontariackie, a także rejestrują darowizny wraz z kwotami i datami. Monitorują również wydatki, interakcje z mediami, opinie publiczne i wyniki ankiet powiązanych z konkretnymi regionami i okresami.

Baza danych powinna umożliwiać analizę skuteczności kampanii, aktywności darczyńców, uczestnictwa w wydarzeniach oraz wyników wyborów. Historyczne zmiany w przynależności, rolach lub wynikach muszą być zachowane, a system powinien umożliwiać porównywanie danych między okresami bez duplikowania danych opisowych.

Please note: In this task, any topics that are not specifically assigned to you will not be accepted

You are free to use any design tool you prefer, but please make sure the final result is of good quality and visually clear, with attention to both color and design.
Here are several examples to choose from:

- draw.io 
- https://dbdiagram.io/d﻿
- PgModeler.io﻿
- drawSQL﻿
- StarUML (for the guideline address the video ER Diagram)

Your model will be applied in the DDL task


## Documentation

Provide a written explanation of your modeling process and design decisions.

Your documentation must explain:

- why entities are separated into individual tables
- why relationships have specific cardinalities
- how normalization to 3NF was achieved
- how the model preserves historical data
- which constraints enforce data integrity
- which assumptions influenced your design

AI tools may be used only for assistance. Generic or template-based explanations will not be accepted.

Use the provided business description template.

## Result
Submit the result in the form of a graphical image: DB_Name_Surname_HW_YourTopic_diagram.png in git
Additionally attach a document in git describing your model (business description and your step-by-step approach to modeling using the template above): DB_Name_Surname_HW_YourTopic_descriptions.docx
name of the PR should be: DB_HW_YourTopic
name of the Branch should be: DB_HW_YourTopic
In the 'Answer' section below in Learn , please provide your repository link

