function out=run_india_weekly(dataDir,treasuryFile)
% Confirmed experiment. Run from MATLAB with CVX installed.
% dataDir contains apsez3yr.csv,nfil3yr.csv,HC3yr.csv,eternal3yr.csv.
% treasuryFile: full path to India 3-month annual yield CSV (percent).
if nargin<1, dataDir=pwd; end
if nargin<2
    [f,p]=uigetfile('*.csv','Select India 3-month Treasury yield CSV');
    assert(~isequal(f,0),'Treasury CSV required.');
    treasuryFile=fullfile(p,f);
end
cfg=struct('T',10,'K',5,'J',4,'delta',.7,'seed',42,'support',10, ...
    'shockMode','unitVariance','pqSource','historical','piGrid',logspace(-3,2,2000), ...
    'lambda',1.75,'a',1.2,'theta',.002,'epsilon',.05,'trainFraction',.8);
names={'APSEZ','NFIL','HindustanCopper','Eternal'};
files={'apsez3yr.csv','nfil3yr.csv','HC3yr.csv','eternal3yr.csv'};
paths=cellfun(@(f)fullfile(dataDir,f),files,'UniformOutput',false);
D=rlpm_weekly_data(paths,treasuryFile);
out=rlpm_weekly_backtest(D,cfg,names);
out.cfg=cfg; out.data=D;
disp(out.summary);
outputDir=fullfile(dataDir,'rlpm_weekly_output');
if ~isfolder(outputDir), mkdir(outputDir); end
writetable(out.summary,fullfile(outputDir,'summary.csv'));
writetable(out.series,fullfile(outputDir,'weekly_wealth.csv'));
save(fullfile(outputDir,'results.mat'),'out');
figure('Name','Weekly RLPM wealth');
plot(out.series.Date,out.series.PrintedWealth,'LineWidth',1.5); hold on
plot(out.series.Date,out.series.AlgebraicWealth,'LineWidth',1.5);
plot(out.series.Date,out.series.EqualWeightWealth,'--','LineWidth',1.2);
yline(1,'k:'); grid on; legend('Printed','Algebraic','Equal-weight buy-and-hold','Location','best');
ylabel('Net wealth (initial = 1)'); xlabel('Date');
exportgraphics(gcf,fullfile(outputDir,'wealth.png'));
figure('Name','Weekly realized returns');
plot(out.series.Date,out.series.PrintedReturn); hold on
plot(out.series.Date,out.series.AlgebraicReturn); yline(0); grid on;
legend('Printed','Algebraic','Location','best'); ylabel('Net weekly return');
exportgraphics(gcf,fullfile(outputDir,'returns.png'));
for k=1:2
    figure('Name',['RLPM weights: ',out.mode{k}]);
    area(out.series.Date(1:end-1),out.weights{k}); ylim([0 1]); grid on;
    legend([{'Cash'},names],'Location','best'); ylabel('Portfolio weight');
    exportgraphics(gcf,fullfile(outputDir,['weights_',out.mode{k},'.png']));
end
end
