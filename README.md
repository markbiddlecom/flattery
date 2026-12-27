# flattery
Sketchup Plugin for Unfolding or Flattening Models. **Requires SketchUp 2021 or later.**

Original source and author of this plugin is at http://www.pumpkinpirate.info/flattery/. But the version up there does not work with latest version of sketchup.
I could not contact the original author regarding the fixes or updates to this plugin, so I went ahead made the fixes myself and put it here for anyone still interested.

I tested the original 1.0.2 release on a Windows machine with Sketchup 2016 and it appears to be working fine. I make no gurantee/warantee on its correctness, use at your own risk.

**Installation**
To install Flattery, copy the file "flattery.rb" and the folder "flattery" from the "src" folder into the SketchUp plugins folder. On Windows, this folder is at 

C:\Users\\***your user name***\\AppData\Roaming\SketchUp\SketchUp 20XX\SketchUp\Plugins (with your SketchUp version in place of 20XX)

Restart Sketchup and enable the Flattery by going to "Window -> Preference -> Extensions" and check the flattery plugin. You should see the flattery toolbar on the sketup now.


**Select before indexing or unfolding**

Index Edges and the Unfold tool both work on the selection, and only beep if it contains no edges. Select the part you want to unfold, including its edges, before you click the Unfold button. Flattery indexes any new edges in it, which lets you reunite split edges later, and then clears the selection so you can pick the first face. See [README.txt](README.txt) for the details and the full user guide.

**Development**

With Ruby 2.7 or later, run `bundle install`, then `bundle exec rake` to lint, test and build. The result is an `.rbz` file in `pkg`, which SketchUp's Extension Manager can install.

**More Info**
For additional info/help please visit the original website or sketchup plugin page, both of which are listed below

* [http://www.pumpkinpirate.info/flattery/](http://www.pumpkinpirate.info/flattery/)
* [http://sketchupplugins.com/plugins/flattery/](http://sketchupplugins.com/plugins/flattery/)
