// First test of a ROOT install: fill a histogram, write it to a file, read it back, draw it
void test_root() {
   TFile f("test.root", "RECREATE");
   TH1F h("h", "Gaussian;x;entries", 50, -4, 4);
   h.FillRandom("gaus", 10000);
   h.Write();
   f.Close();

   TFile g("test.root");
   auto hr = g.Get<TH1F>("h");
   printf("entries %.0f, mean %.3f, sigma %.3f\n", hr->GetEntries(), hr->GetMean(), hr->GetStdDev());
   TCanvas c;
   hr->Draw();
   c.SaveAs("test.png");
}
