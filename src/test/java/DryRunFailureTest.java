import java.nio.file.Path;
import java.util.List;
import java.util.stream.Stream;

import com.sun.security.auth.module.UnixSystem;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.io.TempDir;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.Arguments;
import org.junit.jupiter.params.provider.MethodSource;
import org.testcontainers.containers.BindMode;
import org.testcontainers.containers.GenericContainer;
import org.testcontainers.containers.wait.strategy.Wait;
import org.testcontainers.junit.jupiter.Testcontainers;
import org.testcontainers.utility.MountableFile;
import util.ImageUtil;

import static org.hamcrest.MatcherAssert.assertThat;
import static org.hamcrest.Matchers.containsString;

@Testcontainers
@SuppressWarnings("resource")
public class DryRunFailureTest
{
    private static List<String> imageTags;

    public static Stream<Arguments> getImageTags()
    {
        return imageTags.stream().map(Arguments::of);
    }

    @BeforeAll
    public static void beforeAll() throws Exception
    {
        imageTags = ImageUtil.getImageList();
    }

    @DisplayName("testFailedDryRunDoesNotStartJetty")
    @ParameterizedTest(name = "{displayName}: {0}")
    @MethodSource("getImageTags")
    public void testFailedDryRunDoesNotStartJetty(String imageTag, @TempDir Path jettyBase)
    {
        UnixSystem uds = new UnixSystem();
        long uid = uds.getUid();
        long gid = uds.getGid();
        boolean alpine = imageTag.contains("alpine");

        // A module that does not exist makes start.jar fail, so the dry run fails with it.
        String command = "/docker-entrypoint.sh java -jar $JETTY_HOME/start.jar --module=nosuchmodule; " +
            "echo \"entrypoint exited $?\"; " +
            "[ -f $JETTY_BASE/jetty.start ] || echo 'no jetty.start was left behind'; " +
            "sleep 10";

        // The stale jetty.start is stamped with an old version, so the entrypoint regenerates it.
        MountableFile jettyStart = MountableFile.forClasspathResource("old-jetty-base/jetty.start");
        try (GenericContainer<?> container = new GenericContainer<>("jetty:" + imageTag)
            .withCreateContainerCmdModifier(cmd -> cmd.withUser(alpine ? "0:0" : uid + ":" + gid))
            .withFileSystemBind(jettyBase.toString(), "/var/lib/jetty", BindMode.READ_WRITE)
            .withCopyFileToContainer(jettyStart, "/var/lib/jetty/jetty.start")
            .withCommand("sh", "-c", command)
            .waitingFor(Wait.forLogMessage(".*entrypoint exited.*\\n", 1)))
        {
            container.start();

            String logs = container.getLogs();
            assertThat(logs, containsString("jetty dry run failed"));
            assertThat(logs, containsString("entrypoint exited 1"));
            assertThat(logs, containsString("no jetty.start was left behind"));
        }
    }
}
