require "rails_helper"

RSpec.describe ConsumptionTax do
  describe "税額（amount_for）" do
    it "税率は 8%" do
      expect(ConsumptionTax::RATE_PERCENT).to eq 8
    end

    it "小計 1,200円の税額は 96円" do
      expect(described_class.amount_for(1_200)).to eq 96
    end

    it "小計 0円の税額は 0円" do
      expect(described_class.amount_for(0)).to eq 0
    end

    it "小計 1円の税額は、0.08円を切り捨てて 0円" do
      expect(described_class.amount_for(1)).to eq 0
    end

    it "小計 12円の税額は、0.96円を切り捨てて 0円" do
      expect(described_class.amount_for(12)).to eq 0
    end

    it "小計 13円の税額は、1.04円を切り捨てて 1円" do
      expect(described_class.amount_for(13)).to eq 1
    end

    it "小計 99円の税額は、7.92円を切り捨てて 7円" do
      expect(described_class.amount_for(99)).to eq 7
    end

    it "小計 333円の税額は、26.64円を切り捨てて 26円" do
      expect(described_class.amount_for(333)).to eq 26
    end

    it "税率を 10% に変えると、小計 1,200円の税額は 120円になる" do
      stub_const("ConsumptionTax::RATE_PERCENT", 10)

      expect(described_class.amount_for(1_200)).to eq 120
    end
  end
end
